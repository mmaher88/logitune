#pragma once
#include <cstdint>
#include <vector>
#include "hidpp/HidppTypes.h"

namespace logitune::hidpp::features {

// Haptic feedback (0x19B0) on the MX Master 4 thumb pad. No public spec;
// layout from the OpenMouse-Project protocol notes, confirmed on hardware.
// Config byte 0: flags (bit 0 enabled, bit 1 battery saving, rest kept as read),
// byte 1: strength 0-100.

struct HapticConfig {
    uint8_t flags;
    uint8_t strength;

    bool enabled() const { return flags & 0x01; }
};

class HapticFeedback {
public:
    // Level 0 = off, 1-4 = Subtle, Low, Medium, High as in Logi Options+
    static constexpr uint8_t kStrengths[] = {25, 45, 60, 100};

    static HapticConfig parseConfig(const Report &r);
    static int levelFor(const HapticConfig &cfg);
    // Writes both bytes; level 0 clears the enable bit and keeps the strength
    static std::vector<uint8_t> buildSetConfig(const HapticConfig &current, int level);

    static constexpr uint8_t kFnGetConfig = 0x01;
    static constexpr uint8_t kFnSetConfig = 0x02;
    static constexpr uint8_t kFnPlayEffect = 0x04;
    static constexpr uint8_t kEffectChanged = 0x08;  // what Options+ plays after a strength change
};

} // namespace logitune::hidpp::features
