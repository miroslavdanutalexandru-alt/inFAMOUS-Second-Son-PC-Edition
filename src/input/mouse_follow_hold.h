// SPDX-License-Identifier: GPL-2.0-or-later
// Auto-follow suppression adapted from aliveoutside/infamous-second-son-linux, 5940565,
// which credits axylpup's mouse_aim.cpp. Preserve a pre-existing game setting when releasing.
#pragma once
#include <cstdint>

namespace SecondSon::Input {
class MouseFollowHold {
public:
    void Update(double now, bool moved, std::uint8_t& no_follow) {
        if (moved) {
            if (!owned_) {
                original_ = no_follow;
                owned_ = true;
            }
            last_move_ = now;
            no_follow = 1;
        } else if (owned_ && now - last_move_ >= 5.0) {
            if (no_follow == 1) { no_follow = original_; }
            owned_ = false;
        }
    }
private:
    bool owned_ = false;
    std::uint8_t original_ = 0;
    double last_move_ = 0;
};
} // namespace SecondSon::Input
