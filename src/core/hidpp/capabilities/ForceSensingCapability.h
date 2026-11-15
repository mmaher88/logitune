#pragma once
#include "hidpp/HidppTypes.h"

namespace logitune::hidpp::capabilities {

struct ForceButtonInfo {
    bool changeable = false;
    int defaultForce = 0;
    int maxForce = 0;
    int minForce = 0;
};

struct ForceSensingVariant {
    FeatureId feature;
    uint8_t countFn;
    uint8_t infoFn;
    uint8_t currentFn;
    uint8_t setFn;
    ForceButtonInfo (*parseInfo)(const Report &reply);
    int (*parseCurrent)(const Report &reply);
    std::vector<uint8_t> (*buildSet)(uint8_t button, int force);
};

extern const ForceSensingVariant kForceSensingVariants[1];

} // namespace logitune::hidpp::capabilities
