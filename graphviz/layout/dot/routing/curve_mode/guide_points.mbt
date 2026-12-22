// Copyright (c) 2026 International Digital Economy Academy
// This program is made available under the terms of the Eclipse Public License 2.0.
// SPDX-License-Identifier: EPL-2.0

///|
const DEFAULT_VNODE_WEIGHT : Double = 1.0

///|
priv struct EdgePolylinePointsInput {
  edge : @cgraph.Edge
  tail_name : String
  head_name : String
  tail_anchor : @geom.Point
  head_anchor : @geom.Point
  ranks : Map[String, Int32]
  edge_vnodes : Map[String, Array[String]]
  vnode_ranks : Map[String, Int32]
  vnode_positions : Map[String, @geom.Point]
  rank_y : Map[Int32, Double]
  rank_ht1 : Map[Int32, Double]
  label_width_pt : Double
  label_height_pt : Double?
  default_vnode_weight : Double
}

///|
fn edge_polyline_points(input : EdgePolylinePointsInput) -> Array[@geom.Point] {
  let edge = input.edge
  let tail_name = input.tail_name
  let head_name = input.head_name
  let tail_anchor = input.tail_anchor
  let head_anchor = input.head_anchor
  let ranks = input.ranks
  let edge_vnodes = input.edge_vnodes
  let vnode_ranks = input.vnode_ranks
  let vnode_positions = input.vnode_positions
  let rank_y = input.rank_y
  let rank_ht1 = input.rank_ht1
  let label_width_pt = input.label_width_pt
  let label_height_pt = input.label_height_pt
  let default_vnode_weight = input.default_vnode_weight
  let points : Array[@geom.Point] = [tail_anchor]
  let vnodes = match edge_vnodes.get(@edge_identity.edge_vnode_key(edge)) {
    Some(list) => list
    None => []
  }
  let tail_rank_opt = ranks.get(tail_name)
  let head_rank_opt = ranks.get(head_name)
  if vnodes.length() > 0 {
    match (tail_rank_opt, head_rank_opt) {
      (Some(tail_rank), Some(head_rank)) => {
        let span = head_rank - tail_rank
        if span == 0 {
          let push_flat_point = (name : String) => {
            match vnode_positions.get(name) {
              Some(pos) =>
                if label_width_pt > 0.0 {
                  let half = label_width_pt / 2.0
                  let bend_y = match label_height_pt {
                    Some(height) => {
                      let label_top = pos.y + height / 2.0
                      let source_y = if tail_anchor.x <= head_anchor.x {
                        tail_anchor.y
                      } else {
                        head_anchor.y
                      }
                      let ydelta = (pos.y - source_y) / 6.0
                      let lift = if ydelta > 5.0 { ydelta } else { 5.0 }
                      label_top - lift
                    }
                    None => pos.y
                  }
                  if tail_anchor.x <= head_anchor.x {
                    points.push({ x: pos.x - half, y: bend_y, })
                    points.push({ x: pos.x + half, y: bend_y, })
                  } else {
                    points.push({ x: pos.x + half, y: bend_y, })
                    points.push({ x: pos.x - half, y: bend_y, })
                  }
                } else {
                  points.push(pos)
                }
              None => ()
            }
          }
          if tail_anchor.x <= head_anchor.x {
            for name in vnodes {
              push_flat_point(name)
            }
          } else {
            let mut idx = vnodes.length()
            while idx > 0 {
              idx = idx - 1
              let name = vnodes[idx]
              push_flat_point(name)
            }
          }
        } else {
          let span_f = span.to_double()
          let push_point = (name : String) => {
            match vnode_positions.get(name) {
              Some(pos) =>
                match vnode_ranks.get(name) {
                  Some(rank) => {
                    let t = (rank - tail_rank).to_double() / span_f
                    let interp_x = tail_anchor.x +
                      (head_anchor.x - tail_anchor.x) * t
                    let base_y = match rank_y.get(rank) {
                      Some(value) => value
                      None => pos.y
                    }
                    let base_offset = match rank_ht1.get(rank) {
                      Some(value) => value
                      None => 0.0
                    }
                    let y = base_y + base_offset
                    let x = pos.x * default_vnode_weight +
                      interp_x * (1.0 - default_vnode_weight)
                    points.push({ x, y, })
                  }
                  None => ()
                }
              None => ()
            }
          }
          if tail_rank <= head_rank {
            for name in vnodes {
              push_point(name)
            }
          } else {
            let mut idx = vnodes.length()
            while idx > 0 {
              idx = idx - 1
              let name = vnodes[idx]
              push_point(name)
            }
          }
        }
      }
      _ => ()
    }
  }
  points.push(head_anchor)
  points
}
