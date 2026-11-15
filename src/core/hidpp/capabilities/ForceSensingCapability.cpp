#include "ForceSensingCapability.h"

namespace logitune::hidpp::capabilities {
namespace {

int bigEndian16(const Report &reply, int offset)
{
    return (reply.params[offset] << 8) | reply.params[offset + 1];
}

ForceButtonInfo parseInfo(const Report &reply)
{
    return {
        .changeable = bool(bigEndian16(reply, 0) & 0x01),
        .defaultForce = bigEndian16(reply, 2),
        .maxForce = bigEndian16(reply, 4),
        .minForce = bigEndian16(reply, 6),
    };
}

int parseCurrent(const Report &reply)
{
    return bigEndian16(reply, 0);
}

std::vector<uint8_t> buildSet(uint8_t button, int force)
{
    return {button, static_cast<uint8_t>((force >> 8) & 0xff),
            static_cast<uint8_t>(force & 0xff)};
}

} // namespace

const ForceSensingVariant kForceSensingVariants[1] = {
    {FeatureId::ForceSensingButton, 0, 1, 2, 3, &parseInfo, &parseCurrent, &buildSet},
};

} // namespace logitune::hidpp::capabilities
