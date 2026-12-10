angular.module('beamng.apps')
.directive('driftAngleHud', [function () {
  return {
    templateUrl: '/ui/modules/apps/driftAngleHud/app.html',
    replace: true,
    restrict: 'EA',
    scope: {},
    controller: 'DriftAngleHudCtrl'
  }
}])

.controller('DriftAngleHudCtrl', ['$scope', '$timeout', function ($scope, $timeout) {
  $scope.data = {
    angle: 0,
    absAngle: 0,
    avgAngle: 0,
    avgAngleFormatted: '0',
    phase: 'idle',
    cooldownRemaining: 0,
    cooldownFormatted: '10.0',
    rawPoints: 0,
    rawPointsFormatted: '0',
    baseMult: 1,
    effMult: 1,
    bonus: 0,
    nextIn: 0,
    nextInFormatted: '5.0',
    activeTime: 0,
    activeTimeFormatted: '0.0',
    absAngleFormatted: '0'
  }

  $scope.popup = null
  $scope.popupPhase = null
  $scope.isCombo = false
  $scope.showAvg = false
  $scope.pointsStyle = { color: '#8a8a8a', 'text-shadow': 'none' }
  $scope.isMillionPlus = false
  $scope.pointsKick = false
  $scope.totalScore = 0
  $scope.totalFormatted = '0'
  $scope.driftsCount = 0
  $scope.ticks = ['10%', '20%', '30%', '40%', '50%', '60%', '70%', '80%', '90%']

  $scope.fillStyle = { background: 'transparent', left: '50%', width: '0%' }
  $scope.timeBarStyle = { width: '0%', background: '#6c00ff' }
  $scope.avgDotLeft = '50%'
  $scope.angleColor = '#cfcfcf'
  $scope.popupGlow = ''

  var dismissPromise = null
  var fadePromise = null
  var pointsKickPromise = null
  var prevRawPoints = 0

  function fmtSpaces(n) {
    return Math.floor(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, '\u00A0')
  }

  function fmtPipes(n) {
    return Math.floor(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, '|')
  }

  function lerp(a, b, t) {
    return Math.round(a + (b - a) * t)
  }

  function pointsColor(raw) {
    if (raw <= 0) return '#8a8a8a'
    if (raw >= 1000000) return '#8c00ff'
    var t = (raw - 1) / 999999
    var r = lerp(255, 140, t)
    var g = lerp(255, 0, t)
    var b = 255
    return 'rgb(' + r + ',' + g + ',' + b + ')'
  }

  function updatePointsVisual(raw) {
    var p = raw || 0

    if (prevRawPoints < 1000000 && p >= 1000000) {
      $scope.pointsKick = false
      if (pointsKickPromise) {
        $timeout.cancel(pointsKickPromise)
      }
      $scope.pointsKick = true
      pointsKickPromise = $timeout(function () {
        $scope.pointsKick = false
        pointsKickPromise = null
      }, 190)
    }

    $scope.isMillionPlus = p >= 1000000
    $scope.pointsStyle = {
      color: pointsColor(p),
      'text-shadow': $scope.isMillionPlus
        ? '6px 0 14px rgba(255,210,120,0.45), 0 0 10px rgba(140,0,255,0.45)'
        : ($scope.data.phase === 'drifting' ? '0 0 8px rgba(108,0,255,.3)' : 'none')
    }

    prevRawPoints = p
  }

  $scope.multColor = function (m) {
    if (m <= 1) return '#cfcfcf'
    if (m <= 3) return '#6c00ff'
    if (m <= 7) return '#a855f7'
    if (m <= 15) return '#f59e0b'
    if (m <= 30) return '#f97316'
    if (m <= 60) return '#ef4444'
    return '#ff0050'
  }

  function updateDerived() {
    var d = $scope.data
    var absA = d.absAngle || 0
    var avg = d.avgAngle || 0
    var mc = $scope.multColor(d.baseMult)

    var fillPct = Math.min((absA / 85) * 100, 100)
    var isRight = (d.angle || 0) >= 0
    $scope.fillStyle = {
      background: 'linear-gradient(' + (isRight ? '90deg' : '270deg') + ', #6c00ff, #9333ea)',
      left: isRight ? '50%' : (50 - fillPct) + '%',
      width: fillPct + '%',
      'box-shadow': d.phase === 'drifting' ? '0 0 12px rgba(108,0,255,0.5)' : 'none'
    }

    var avgPct = Math.min((Math.abs(avg) / 85) * 100, 100)
    $scope.avgDotLeft = (50 + (avg >= 0 ? avgPct : -avgPct) * 0.5) + '%'
    $scope.showAvg = d.rawPoints > 0 || d.phase === 'cooldown'

    var timePct = Math.min((d.activeTime / 10000) * 100, 100)
    $scope.timeBarStyle = {
      width: timePct + '%',
      background: 'linear-gradient(90deg, #6c00ff, ' + mc + ')'
    }

    $scope.angleColor = d.phase === 'drifting'
      ? (absA > 45 ? '#f97316' : absA > 25 ? '#a855f7' : '#d8b4fe')
      : '#cfcfcf'

    $scope.isCombo = d.phase === 'drifting' || d.phase === 'cooldown'

    if ($scope.popup) {
      var pc = $scope.multColor($scope.popup.baseMult)
      $scope.popupGlow = '0 0 40px ' + pc + '80, 0 0 80px ' + pc + '30'
    }

    updatePointsVisual(d.rawPoints)
  }

  function showPopup(d) {
    var eff = d.finalEffMult || 1
    $scope.popup = {
      finalScore: d.finalScore,
      finalScoreFormatted: fmtSpaces(d.finalScore),
      rawPoints: d.finalRawPoints,
      rawFormatted: fmtSpaces(d.finalRawPoints),
      baseMult: d.finalBaseMult,
      effMult: eff,
      bonus: d.finalBonus || 0,
      multDisplay: (eff % 1 === 0) ? eff : eff.toFixed(2)
    }

    $scope.totalScore += Math.floor(d.finalScore || 0)
    $scope.totalFormatted = fmtSpaces($scope.totalScore)
    $scope.driftsCount += 1

    $scope.popupPhase = 'show'
    updateDerived()
    scheduleDismiss()
  }

  function scheduleDismiss() {
    cancelTimers()
    dismissPromise = $timeout(function () { $scope.popupPhase = 'fade' }, 3500)
    fadePromise = $timeout(function () {
      $scope.popup = null
      $scope.popupPhase = null
    }, 4200)
  }

  function cancelTimers() {
    if (dismissPromise) {
      $timeout.cancel(dismissPromise)
      dismissPromise = null
    }
    if (fadePromise) {
      $timeout.cancel(fadePromise)
      fadePromise = null
    }
    if (pointsKickPromise) {
      $timeout.cancel(pointsKickPromise)
      pointsKickPromise = null
    }
  }

  function handleIncoming(rawData) {
    var data = rawData
    if (typeof rawData === 'string') {
      try {
        data = JSON.parse(rawData)
      } catch (e) {
        data = {}
      }
    }

    if (!data || !data.type) return

    $scope.$evalAsync(function () {
      if (data.type === 'final') {
        showPopup(data)
        $scope.data.phase = 'idle'
        $scope.data.angle = data.angle || 0
        $scope.data.absAngle = data.absAngle || 0
        $scope.data.absAngleFormatted = Math.round(data.absAngle || 0).toString()
        $scope.data.baseMult = 1
        $scope.data.rawPoints = 0
        $scope.data.bonus = 0
      } else {
        $scope.data = {
          angle: data.angle || 0,
          absAngle: data.absAngle || 0,
          avgAngle: data.avgAngle || 0,
          avgAngleFormatted: Math.abs(data.avgAngle || 0).toFixed(0),
          phase: data.phase || 'idle',
          cooldownRemaining: data.cooldownRemaining || 0,
          cooldownFormatted: (data.cooldownRemaining || 0).toFixed(1),
          rawPoints: data.rawPoints || 0,
          rawPointsFormatted: fmtPipes(data.rawPoints || 0),
          baseMult: data.baseMult || 1,
          effMult: data.effMult || 1,
          bonus: data.bonus || 0,
          nextIn: data.nextIn || 0,
          nextInFormatted: (data.nextIn || 0).toFixed(1),
          activeTime: data.activeTime || 0,
          activeTimeFormatted: (data.activeTime || 0).toFixed(1),
          absAngleFormatted: Math.round(data.absAngle || 0).toString()
        }

        if ($scope.popup && data.phase === 'drifting') {
          cancelTimers()
          $scope.popup = null
          $scope.popupPhase = null
        }
      }

      updateDerived()
    })
  }

  var removeRootListener = $scope.$on('DriftAngleHud', function (event, rawData) {
    handleIncoming(rawData)
  })

  $scope.$on('$destroy', function () {
    if (removeRootListener) {
      removeRootListener()
      removeRootListener = null
    }
    cancelTimers()
  })

  updateDerived()
}])