// SPDX-License-Identifier: GPL-2.0-or-later
// Adapted from the whole-quad-mask fix in HayatoG/iss_pc (originally the SotC port).
// Operations are supplied by the SPIR-V emitter; scalar operations allow exhaustive semantic tests.
#pragma once

namespace SecondSon::Gpu::Gcn {

template <typename Ops>
typename Ops::Value ExpandWholeQuadMask(Ops& op, typename Ops::Value mask) {
    // Fold each nibble into its low bit, then fill that nibble. No bit crosses a quad boundary.
    auto any = op.Or(mask, op.Right(mask, 1));
    any = op.And(op.Or(any, op.Right(any, 2)), 0x11111111u);
    auto pair = op.Or(any, op.Left(any, 1));
    return op.Or(pair, op.Left(pair, 2));
}

} // namespace SecondSon::Gpu::Gcn
