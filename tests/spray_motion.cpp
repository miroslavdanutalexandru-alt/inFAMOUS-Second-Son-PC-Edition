// SPDX-License-Identifier: GPL-2.0-or-later
#include "input/motion.h"
#include <cmath>
#include <cstdlib>
#include <iostream>
using namespace SecondSon::Input;
static void Check(bool ok, const char* why) {
    if (!ok) { std::cerr << why << '\n'; std::exit(1); }
}
int main() {
    VirtualMotion m;
    m.SetSideways(true, true);
    for (int i=0; i<=50; ++i) m.Step(i*.01);
    m.Turn(-100, -100);
    auto s=m.Step(.51);
    auto direction=Rotate(s.orientation, {0,0,-1});
    auto stopped=m.Step(.52);
    Check(std::abs(stopped.angular_velocity.x)+std::abs(stopped.angular_velocity.y)+std::abs(stopped.angular_velocity.z)<.001f,
          "stationary mouse must stop gyro movement");
    m.Turn(.01,0);
    auto recovered=Rotate(m.Step(.53).orientation, {0,0,-1});
    Check(std::abs(recovered.x-direction.x)>.0001f, "reverse movement must immediately change aim");
    for(int i=0;i<140;++i) {
        m.Turn(.01,0);
        auto d=Rotate(m.Step(.54+i*.01).orientation,{0,0,-1});
        Check(std::abs(d.y-direction.y)<.001f, "horizontal movement must preserve downward aim");
    }
    std::cout << "PASS: stationary gyro, reverse movement and horizontal aiming\n";
}
