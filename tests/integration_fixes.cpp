// SPDX-License-Identifier: GPL-2.0-or-later
#include <cstdint>
#include <iostream>
#include <cstdlib>
#include <limits>
#include "runtime/gpu/gcn/whole_quad_mask.h"
#include "input/mouse_follow_hold.h"
#include "input/dual_touchpad.h"
#include "runtime/gpu/upscale/scene_jitter.h"

struct ScalarMaskOps {
    using Value = std::uint32_t;
    Value Or(Value a, Value b) { return a | b; }
    Value And(Value a, Value b) { return a & b; }
    Value Right(Value a, Value b) { return a >> b; }
    Value Left(Value a, Value b) { return a << b; }
};
static void Check(bool ok, const char* message) {
    if (!ok) { std::cerr << "FAIL: " << message << '\n'; std::exit(1); }
}
static std::uint32_t Expected(std::uint32_t mask) {
    std::uint32_t result = 0;
    for (unsigned lane = 0; lane < 32; ++lane) {
        if (mask & (1u << lane)) { result |= 15u << ((lane / 4) * 4); }
    }
    return result;
}
int main() {
    using SecondSon::Gpu::Upscale::UsesMaterialLodBias;
    Check(UsesMaterialLodBias(0), "depth coverage retains material texture bias");
    Check(!UsesMaterialLodBias(1), "single-target effects retain original texture sampling");
    Check(!UsesMaterialLodBias(2), "dual-target effects retain original texture sampling");
    Check(UsesMaterialLodBias(3) && UsesMaterialLodBias(8), "G-buffer materials retain detail bias");
    using SecondSon::Gpu::Upscale::IsJitteredGeometry;
    Check(IsJitteredGeometry(6, 1, false, 0x767), "small world quad uses the same jitter as the road");
    Check(IsJitteredGeometry(3, 1, false, 0x22), "equality-tested small surface follows scene depth");
    Check(!IsJitteredGeometry(3, 1, false, 0x76), "always-passing depth clear remains unshifted");
    Check(!IsJitteredGeometry(6, 1, false, 0x72), "screen-space composite remains unshifted");
    Check(!IsJitteredGeometry(30, 1, false, 0), "UI without depth test is not scene geometry");
    Check(IsJitteredGeometry(30, 1, false, 0x62), "ordinary scene meshes retain jitter");
    Check(IsJitteredGeometry(0, 1, true, 0x62), "indirect scene meshes retain jitter");
    ScalarMaskOps ops;
    auto check_mask = [&](std::uint32_t mask) {
        Check(SecondSon::Gpu::Gcn::ExpandWholeQuadMask(ops, mask) == Expected(mask), "whole quad mask");
    };
    for (std::uint32_t mask = 0; mask < 65536; ++mask) {
        check_mask(mask);
        check_mask(mask << 16);
        check_mask(mask | ((65535u - mask) << 16));
    }
    std::uint32_t random = 0x31415926;
    for (unsigned i = 0; i < 100000; ++i) {
        random ^= random << 13; random ^= random >> 17; random ^= random << 5;
        check_mask(random);
    }
    SecondSon::Input::MouseFollowHold follow;
    std::uint8_t flag = 0;
    follow.Update(0, false, flag); Check(flag == 0, "idle leaves game setting alone");
    follow.Update(1, true, flag); Check(flag == 1, "mouse suppresses auto-follow");
    follow.Update(5.9, false, flag); Check(flag == 1, "hold lasts five seconds");
    follow.Update(6, true, flag); Check(flag == 1, "movement extends hold");
    follow.Update(10.9, false, flag); Check(flag == 1, "extended hold remains");
    follow.Update(11, false, flag); Check(flag == 0, "restore original setting after timeout");
    flag = 1;
    follow.Update(20, true, flag); follow.Update(25, false, flag);
    Check(flag == 1, "preserve existing no-follow setting");
    flag = 0;
    follow.Update(30, true, flag); flag = 2; follow.Update(35, false, flag);
    Check(flag == 2, "do not overwrite an intervening game change");
    SecondSon::Input::DualTouch touch{};
    Check(SecondSon::Input::MapDualTouchpad(0, 0, 0.5f, 0.25f, touch) &&
          touch.finger == 0 && touch.x == 0.25f && touch.y == 0.25f, "left trackpad");
    Check(SecondSon::Input::MapDualTouchpad(1, 0, 0.5f, 0.75f, touch) &&
          touch.finger == 1 && touch.x == 0.75f && touch.y == 0.75f, "right trackpad uses separate finger");
    Check(SecondSon::Input::MapDualTouchpad(1, 0, 2, -1, touch) && touch.x == 1 && touch.y == 0,
          "clamp touch coordinates");
    Check(!SecondSon::Input::MapDualTouchpad(2, 0, 0, 0, touch), "reject unsupported touchpad");
    Check(!SecondSon::Input::MapDualTouchpad(0, 1, 0, 0, touch), "ignore extra physical fingers");
    Check(!SecondSon::Input::MapDualTouchpad(0, 0, std::numeric_limits<float>::quiet_NaN(), 0, touch),
          "reject nonfinite coordinates");
    std::cout << "PASS: 296608 quad masks, mouse auto-follow lifecycle, dual-trackpad mapping\n";
}
