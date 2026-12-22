// Copyright (c) 2026 International Digital Economy Academy
// This program is made available under the terms of the Eclipse Public License 2.0.
// SPDX-License-Identifier: EPL-2.0

///|
fn segment_intersects_rect(
  start : @geom.Point,
  end : @geom.Point,
  rect : @geom.Rect,
  eps : Double,
) -> Bool {
  let dx = end.x - start.x
  let dy = end.y - start.y
  let mut t0 = 0.0
  let mut t1 = 1.0
  let update = (p : Double, q : Double) => {
    if Double::abs(p) < 0.0000001 {
      if q < 0.0 {
        return false
      } else {
        return true
      }
    }
    let r = q / p
    if p < 0.0 {
      if r > t1 {
        return false
      }
      if r > t0 {
        t0 = r
      }
    } else {
      if r < t0 {
        return false
      }
      if r < t1 {
        t1 = r
      }
    }
    true
  }
  if !update(-dx, start.x - rect.llx) {
    return false
  }
  if !update(dx, rect.urx - start.x) {
    return false
  }
  if !update(-dy, start.y - rect.lly) {
    return false
  }
  if !update(dy, rect.ury - start.y) {
    return false
  }
  if t1 < 0.0 || t0 > 1.0 {
    return false
  }
  let min_t = if t0 < 0.0 { 0.0 } else { t0 }
  let max_t = if t1 > 1.0 { 1.0 } else { t1 }
  if max_t <= eps || min_t >= 1.0 - eps {
    return false
  }
  true
}

///|
priv struct RoutePointState {
  points : Array[@geom.Point]
  using_pathplan : Bool
  pathplan_boxes : Array[@geom.Rect]
  pathplan_points : Array[@geom.Point]
  route_barriers : Array[(@geom.Point, @geom.Point)]
  pathplan_segments : Array[@routesplines.PathplanSegment]
}

///|
fn sameport_path_port_box(
  center : @geom.Point,
  anchor : @geom.Point,
  group_size : Int32,
) -> @geom.Rect {
  // Graphviz parity: large sameport groups keep a tiny inward port-box offset;
  // this preserves oldarrows/honda routing-label snapshots exactly.
  let (bx, by) = if group_size > 3 {
    let dx = anchor.x - center.x
    let dy = anchor.y - center.y
    let len = Double::sqrt(dx * dx + dy * dy)
    if len > 0.0 {
      let offset = 0.005
      (anchor.x - dx / len * offset, anchor.y - dy / len * offset)
    } else {
      (anchor.x, anchor.y)
    }
  } else {
    (anchor.x, anchor.y)
  }
  let eps = if group_size > 3 { 0.005 } else { 0.01 }
  { llx: bx - eps, lly: by - eps, urx: bx + eps, ury: by + eps, }
}

///|
/// Graphviz parity: pathplan polyline aligned to refs/graphviz/lib/pathplan/* + lib/common/routespl.c (fixtures).
/// Do not change behavior without updating fixtures/tests.
priv struct PathplanRoutePointsInput {
  base : EdgeRouteBase
  has_any_edge_label : Bool
  ranks : Map[String, Int32]
  vnode_info : EdgeVnodeInfo
  x_groups : Map[Int32, Array[String]]
  rank_y : Map[Int32, Double]
  rank_ht1 : Map[Int32, Double]
  rank_ht2 : Map[Int32, Double]
  nodesep_pt : Double
  path_left_bound : Double
  path_right_bound : Double
  ranksep_pt : Double
  routing_context : RoutingContext
  guide_points : Array[@geom.Point]
}

///|
/// Graphviz parity: pathplan route-point input keeps route geometry/rank maps
/// grouped so pathplan invocation and fallback order remain explicit.
/// Do not change behavior without updating fixtures/tests.
fn compute_pathplan_route_points(
  input : PathplanRoutePointsInput,
) -> RoutePointState {
  let mut route_barriers : Array[(@geom.Point, @geom.Point)] = []
  let mut pathplan_boxes : Array[@geom.Rect] = []
  let mut pathplan_points : Array[@geom.Point] = []
  let mut pathplan_segments : Array[@routesplines.PathplanSegment] = []
  let (points, pathplan_used) = if !input.base.is_flat_edge ||
    (!input.base.is_flat_adjacent && input.base.mid_label_width_pt <= 0.0) {
    // Graphviz parity: record_path port boxes narrow pathplan bounds (shapes.c).
    let tail_port_box : @geom.Rect? = if !input.base.tail_clip_enabled &&
      input.base.tail_sameport_group_size > 0 {
      Some(
        sameport_path_port_box(
          input.base.tail_pos,
          input.base.tail_anchor,
          input.base.tail_sameport_group_size,
        ),
      )
    } else if input.base.tail_port_side == 0 {
      input.base.tail_record_path_box
    } else {
      None
    }
    let head_port_box : @geom.Rect? = if !input.base.head_clip_enabled &&
      input.base.head_sameport_group_size > 0 {
      Some(
        sameport_path_port_box(
          input.base.head_pos,
          input.base.head_anchor,
          input.base.head_sameport_group_size,
        ),
      )
    } else if input.base.head_port_side == 0 {
      input.base.head_record_path_box
    } else {
      None
    }
    match
      @routesplines.edge_pathplan_polyline(
        input.base.edge,
        input.base.tail_name,
        input.base.head_name,
        input.base.tail_anchor,
        input.base.head_anchor,
        input.base.layout_rankdir,
        input.base.tail_port_side,
        input.base.head_port_side,
        tail_port_box,
        head_port_box,
        input.ranksep_pt,
        input.ranks,
        input.vnode_info.vnode_ranks,
        input.vnode_info.edge_vnodes,
        input.routing_context.merged_positions,
        input.routing_context.pathplan_route_sizes,
        input.routing_context.pathplan_mval_route_sizes,
        input.vnode_info.vnode_sizes,
        input.routing_context.path_cluster_keys,
        input.routing_context.path_vnode_clusters,
        input.routing_context.cluster_bboxes,
        input.x_groups,
        input.routing_context.path_order_index,
        input.routing_context.path_adjacency.out_edges,
        input.routing_context.path_adjacency.in_edges,
        input.rank_y,
        input.rank_ht1,
        input.rank_ht2,
        input.nodesep_pt,
        input.path_left_bound,
        input.path_right_bound,
        input.has_any_edge_label,
        vnode_origin_clusters=input.routing_context.path_vnode_origin_clusters,
      ) {
      Some(result) => {
        route_barriers = result.barriers
        pathplan_boxes = result.boxes
        pathplan_points = result.points.copy()
        pathplan_segments = result.segments
        (result.points, true)
      }
      None => (input.guide_points, false)
    }
  } else {
    (input.guide_points, false)
  }
  {
    points,
    using_pathplan: pathplan_used,
    pathplan_boxes,
    pathplan_points,
    route_barriers,
    pathplan_segments,
  }
}

///|
/// Graphviz parity: route point tweaks aligned to refs/graphviz/lib/dotgen/dotsplines.c (fixtures).
/// Do not change behavior without updating fixtures/tests.
priv struct AdjustRoutePointsInput {
  points : Array[@geom.Point]
  base : EdgeRouteBase
  head_port_rect : @geom.Rect?
  has_explicit_port : Bool
  using_pathplan : Bool
  nodesep_pt : Double
}

///|
fn adjust_route_points(input : AdjustRoutePointsInput) -> Array[@geom.Point] {
  let base = input.base
  let head_port_rect = input.head_port_rect
  let has_explicit_port = input.has_explicit_port
  let using_pathplan = input.using_pathplan
  let nodesep_pt = input.nodesep_pt
  let mut points = input.points
  let touch_eps = max_double(@record_geometry.RECORD_BORDER_PT + 0.01, 1.5)
  let head_lr_touch = match head_port_rect {
    Some(rect) => {
      let node_rect = @edge_spline.port_side_rect(base.head_pos, base.head_size)
      Double::abs(rect.llx - node_rect.llx) <= touch_eps ||
      Double::abs(rect.urx - node_rect.urx) <= touch_eps
    }
    None => false
  }
  let head_tb_touch = match head_port_rect {
    Some(rect) => {
      let node_rect = @edge_spline.port_side_rect(base.head_pos, base.head_size)
      Double::abs(rect.lly - node_rect.lly) <= touch_eps ||
      Double::abs(rect.ury - node_rect.ury) <= touch_eps
    }
    None => false
  }
  let detour_ok = match base.layout_rankdir {
    RankDir::TB | RankDir::BT => head_tb_touch && !head_lr_touch
    RankDir::LR | RankDir::RL => head_lr_touch && !head_tb_touch
  }
  if points.length() <= 2 && has_explicit_port && detour_ok && !using_pathplan {
    let tail_rect = @edge_spline.port_side_rect(base.tail_pos, base.tail_size)
    let head_rect = @edge_spline.port_side_rect(base.head_pos, base.head_size)
    let anchor_eps = 0.02
    let needs_detour = segment_intersects_rect(
      base.tail_anchor,
      base.head_anchor,
      head_rect,
      anchor_eps,
    )
    if needs_detour {
      points = detour_polyline_for_rects({
        tail: base.tail_anchor,
        head: base.head_anchor,
        tail_rect,
        head_rect,
        nodesep_pt,
        rankdir: base.layout_rankdir,
      })
    }
  }
  if has_explicit_port &&
    base.has_side_anchor &&
    points.length() <= 2 &&
    !using_pathplan {
    let offset = max_double(4.0, nodesep_pt * 0.5)
    let kinked : Array[@geom.Point] = [base.tail_anchor]
    if base.tail_slope.x != 0.0 || base.tail_slope.y != 0.0 {
      kinked.push(
        @edge_spline.point_add(
          base.tail_anchor,
          @edge_spline.point_scale(base.tail_slope, offset),
        ),
      )
    }
    if base.head_slope.x != 0.0 || base.head_slope.y != 0.0 {
      kinked.push(
        @edge_spline.point_add(
          base.head_anchor,
          @edge_spline.point_scale(base.head_slope, -offset),
        ),
      )
    }
    kinked.push(base.head_anchor)
    points = kinked
  }
  points
}
