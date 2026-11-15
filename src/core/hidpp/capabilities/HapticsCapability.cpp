#include "HapticsCapability.h"

#include <algorithm>

namespace logitune::hidpp::capabilities {

static std::vector<uint8_t> buildPlay(uint8_t waveform) { return {waveform}; }

static HapticConfig parseConfig(const Report &reply)
{
    return {
        .enabled = bool(reply.params[0] & 0x01),
        .level = reply.params[1],
        .fourLevelsOnly = bool(reply.params[2] & 0x01),
    };
}

static std::vector<uint8_t> buildSetConfig(bool enabled, int level)
{
    return {static_cast<uint8_t>(enabled ? 0x01 : 0x00),
            static_cast<uint8_t>(std::clamp(level, 0, 100))};
}

const HapticsVariant kHapticsVariants[1] = {
    {FeatureId::Haptics, 4, &buildPlay, 1, 2, &parseConfig, &buildSetConfig},
};

} // namespace logitune::hidpp::capabilities
