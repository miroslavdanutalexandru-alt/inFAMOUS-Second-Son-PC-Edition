// SPDX-License-Identifier: GPL-2.0-or-later
// Steam controller/deck mapping adapted from HayatoG/iss_pc 30c3f7a.
#pragma once
#include <algorithm>
#include <cmath>

namespace SecondSon::Input {
struct DualTouch {
    int finger;
    float x, y;
};
inline bool MapDualTouchpad(int pad, int finger, float x, float y, DualTouch& out) {
    if (pad < 0 || pad > 1 || finger != 0 || !std::isfinite(x) || !std::isfinite(y)) {
        return false;
    }
    out = {pad, (std::clamp(x, 0.0f, 1.0f) + pad) * 0.5f, std::clamp(y, 0.0f, 1.0f)};
    return true;
}
} // namespace SecondSon::Input
