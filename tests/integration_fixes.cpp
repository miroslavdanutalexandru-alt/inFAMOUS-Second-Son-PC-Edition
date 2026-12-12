// SPDX-License-Identifier: GPL-2.0-or-later
#include <cstdint>
#include <iostream>
#include <cstdlib>
#include <limits>
#include "runtime/gpu/gcn/whole_quad_mask.h"
#include "input/mouse_follow_hold.h"
#include "input/dual_touchpad.h"
#include "runtime/gpu/upscale/scene_jitter.h"
#include "runtime/gpu/dyn_res_governor.h"
#include "runtime/audio/gain_ramp.h"
#include "runtime/gpu/upscale/dlss_preset.h"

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
    namespace DR = SecondSon::Gpu::DynRes;
    Check(DR::FloorLevel(75) == 6 && DR::FloorLevel(50) == 4 && DR::FloorLevel(80) == 7, "dynres floor levels");
    const DR::Size base{2560, 1440};
    const DR::Size l6 = DR::LevelSize(base, 6);
    Check(l6.width == 1920 && l6.height == 1080, "dynres level 6/8 of 2560x1440");
    Check(DR::LevelSize(base, 8).width == 2560 && DR::LevelSize({1280, 720}, 4).width == 640 &&
          DR::LevelSize({1280, 720}, 4).height == 360, "dynres ladder bounds");
    {
        DR::Governor g;
        double t = 0;
        auto win = [&](double ms) { t += 200; return g.OnWindow(ms, 13.9, 6, t); };
        Check(win(15).step == DR::Governor::Step::None, "dynres one window over budget holds");
        Check(win(15).step == DR::Governor::Step::Down && g.Level() == 7, "dynres two windows over budget step down");
        Check(win(15).step == DR::Governor::Step::None, "dynres settle window after a step");
        win(15);
        Check(win(15).step == DR::Governor::Step::Down && g.Level() == 6, "dynres second step down");
        win(15); win(15);
        Check(win(15).step == DR::Governor::Step::None && g.Level() == 6, "dynres floor holds");
        win(5); win(5); win(5); // (settle-free: no step happened)
        Check(g.Level() == 7, "dynres three headroom windows step up");
        win(5);                 // settle
        Check(win(9).step == DR::Governor::Step::None && g.Level() == 7, "dynres predicted over 0.8x budget holds");
        win(15);
        const auto r = win(15);
        Check(r.step == DR::Governor::Step::Down && r.up_windows_doubled && g.UpWindows() == 6,
              "dynres undone step up doubles the windows needed");
        win(1); // settle
        for (int i = 0; i < 5; ++i) win(1);
        Check(g.Level() == 6, "dynres needs the doubled run of windows");
        win(1);
        Check(g.Level() == 7, "dynres steps up after the doubled run");
        t += 61000;
        Check(win(10).up_windows_reset && g.UpWindows() == 3, "dynres windows needed reset after 60 s");
        g.Skip();
        Check(g.ClampTo(8) && g.Level() == 8, "dynres floor raise clamps the level");
    }
    {
        // effects first: two effect stages before the scene, the scene back first on the way up
        DR::Governor g;
        g.SetFxStages(2);
        double t = 0;
        auto win = [&](double ms) { t += 200; return g.OnWindow(ms, 13.9, 6, t); };
        win(15);
        DR::Governor::Result r = win(15);
        Check(r.step == DR::Governor::Step::Down && r.fx_step && g.Fx() == 1 && g.Level() == 8,
              "dynres first step down lowers the effects");
        win(15); win(15);
        r = win(15);
        Check(r.fx_step && g.Fx() == 2 && g.Level() == 8, "dynres second effect stage");
        win(15); win(15);
        r = win(15);
        Check(!r.fx_step && r.step == DR::Governor::Step::Down && g.Level() == 7 && g.Fx() == 2,
              "dynres scene steps only after the effect stages");
        win(1); // settle
        win(1); win(1);
        r = win(1);
        Check(!r.fx_step && r.step == DR::Governor::Step::Up && g.Level() == 8 && g.Fx() == 2,
              "dynres scene recovers before the effects");
        win(1);
        win(1); win(1);
        r = win(1);
        Check(r.fx_step && r.step == DR::Governor::Step::Up && g.Fx() == 1, "dynres effects come back last");
        win(1);
        win(12); win(12); win(12);
        Check(g.Fx() == 1, "dynres effect step up needs 1.15x the time under 0.8x the budget");
        Check(g.SetFxStages(0) && g.Fx() == 0, "dynres effect stages withdrawn");
        DR::Governor none;
        double t2 = 0;
        none.OnWindow(15, 13.9, 6, t2 += 200);
        r = none.OnWindow(15, 13.9, 6, t2 += 200);
        Check(!r.fx_step && none.Level() == 7, "dynres without effect stages steps the scene at once");
    }
    {
        using SecondSon::Gpu::Upscale::KeepHistoryWithoutVelocity;
        Check(KeepHistoryWithoutVelocity(true, 1, 8) && KeepHistoryWithoutVelocity(true, 8, 8),
              "a short run of 3D frames without a velocity pass keeps the upscaler history");
        Check(!KeepHistoryWithoutVelocity(true, 9, 8), "a run longer than the hold resets the history");
        Check(!KeepHistoryWithoutVelocity(false, 1, 8), "a frame that is not the 3D scene resets the history");
        Check(!KeepHistoryWithoutVelocity(true, 1, 0), "hold 0 is the old reset at once");
    }
    {
        using SecondSon::Audio::GainRampEnd;
        const std::uint32_t fade = 150 * 48000 / 1000, buf = 1024;
        float g = 1.0f;
        int buffers = 0;
        while (g > 0.0f && buffers < 100) {
            g = GainRampEnd(g, 0.0f, buf, fade);
            ++buffers;
        }
        Check(g == 0.0f && buffers == 8, "a mute fades to silence over ~150 ms of 1024-frame buffers");
        Check(GainRampEnd(0.0f, 0.1f, buf, fade) == 0.1f, "a small change within one buffer's step lands exactly");
        Check(GainRampEnd(1.0f, 0.0f, buf, 0) == 0.0f, "fade 0 is the old hard step");
        Check(GainRampEnd(0.0f, 1.0f, buf, fade) > 0.0f && GainRampEnd(0.0f, 1.0f, buf, fade) < 0.2f,
              "an unmute ramps up, not a step");
    }
    {
        using SecondSon::Gpu::Upscale::ParseDlssPreset;
        using SecondSon::Gpu::Upscale::kNoDlssPreset;
        Check(ParseDlssPreset("K") == 11 && ParseDlssPreset("m") == 13 && ParseDlssPreset("E") == 5,
              "DLSS presets map to NGX's render preset values");
        Check(ParseDlssPreset("0") == 0 && ParseDlssPreset("default") == 0, "0 / default is the driver's choice");
        Check(ParseDlssPreset("G") == kNoDlssPreset && ParseDlssPreset("KK") == kNoDlssPreset &&
                  ParseDlssPreset("") == kNoDlssPreset,
              "reserved, removed or malformed presets are refused");
    }
    std::cout << "PASS: 296608 quad masks, mouse auto-follow lifecycle, dual-trackpad mapping, dynres governor + effects first, upscaler history hold, audio fade, DLSS preset\n";
}
