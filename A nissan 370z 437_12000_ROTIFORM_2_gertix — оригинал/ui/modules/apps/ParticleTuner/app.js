angular.module('beamng.apps').directive('particleTuner', [function () {
    return {
        templateUrl: '/ui/modules/apps/ParticleTuner/app.html',
        replace: true,
        restrict: 'EA',
        link: function (scope, element, attrs) {
            
            scope.valSmokeCount = 1;
            scope.valSmokeWidth = 0.1;
            scope.valSparkCount = 1;
            scope.valSparkWidth = 0.1;
            scope.disableAll = false;


            scope.sliderSmokeCount = 0; 
            scope.sliderSparkCount = 0;
            scope.sliderSmokeWidth = 0.1;
            scope.sliderSparkWidth = 0.1;



            function smokeCountFromSlider(pct) { 
                if (pct <= 20) return parseFloat((pct / 20).toFixed(2));
                var ratio = (pct - 20) / 80;
                return Math.round(1 + ratio * 31);
            }
            function smokeCountToSlider(val) {
                if (val <= 1) return val * 20;
                return 20 + ((val - 1) / 31) * 80;
            }


            function sparkCountFromSlider(pct) { 
                if (pct <= 10) return parseFloat((pct / 10).toFixed(2));
                if (pct <= 30) return Math.round(1 + ((pct - 10) / 20) * 9);
                if (pct <= 60) return Math.round(10 + ((pct - 30) / 30) * 90);
                var ratio = (pct - 60) / 40;
                return Math.round(100 + ratio * 400);
            }
            function sparkCountToSlider(val) {
                if (val <= 1) return val * 10;
                if (val <= 10) return 10 + ((val - 1) / 9) * 20;
                if (val <= 100) return 30 + ((val - 10) / 90) * 30;
                return 60 + ((val - 100) / 400) * 40;
            }

            scope.updateValues = function() {
                scope.valSmokeCount = smokeCountFromSlider(scope.sliderSmokeCount);
                scope.valSparkCount = sparkCountFromSlider(scope.sliderSparkCount);
                
                scope.valSmokeWidth = parseFloat(scope.sliderSmokeWidth);
                scope.valSparkWidth = parseFloat(scope.sliderSparkWidth);
            };

            scope.apply = function() {
                var data = {
                    smokeCount: scope.valSmokeCount,
                    smokeWidth: scope.valSmokeWidth,
                    sparkCount: scope.valSparkCount,
                    sparkWidth: scope.valSparkWidth,
                    disableAll: scope.disableAll
                };
                bngApi.engineLua("extensions.custom_particles.apply(jsonDecode('" + JSON.stringify(data) + "'))");
            };

            scope.reset = function() {
                bngApi.engineLua("extensions.custom_particles.reset()");
                syncUI({
                    smokeCount: 1, smokeWidth: 0.1,
                    sparkCount: 1, sparkWidth: 0.1,
                    disableAll: false
                });
            };

            function syncUI(data) {
                scope.$evalAsync(function() {
                    scope.sliderSmokeCount = smokeCountToSlider(data.smokeCount);
                    scope.sliderSmokeWidth = data.smokeWidth;
                    
                    scope.sliderSparkCount = sparkCountToSlider(data.sparkCount);
                    scope.sliderSparkWidth = data.sparkWidth;
                    
                    scope.disableAll = data.disableAll || false;
                    
                    scope.updateValues();
                });
            }

            bngApi.engineLua("extensions.custom_particles.getState()", function(data) {
                if(data) syncUI(data);
            });
        }
    };
}]);