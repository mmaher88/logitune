#include "hidpp/features/HapticFeedback.h"
#include <algorithm>
#include <cstdlib>

namespace logitune::hidpp::features {

HapticConfig HapticFeedback::parseConfig(const Report &r)
{
    return { r.params[0], r.params[1] };
}

int HapticFeedback::levelFor(const HapticConfig &cfg)
{
    if (!cfg.enabled())
        return 0;
    int best = 1;
    for (int i = 1; i < 4; ++i) {
        if (std::abs(kStrengths[i] - cfg.strength) < std::abs(kStrengths[best - 1] - cfg.strength))
            best = i + 1;
    }
    return best;
}

std::vector<uint8_t> HapticFeedback::buildSetConfig(const HapticConfig &current, int level)
{
    level = std::clamp(level, 0, 4);
    if (level == 0)
        return { static_cast<uint8_t>(current.flags & ~0x01), current.strength };
    return { static_cast<uint8_t>(current.flags | 0x01), kStrengths[level - 1] };
}

} // namespace logitune::hidpp::features
