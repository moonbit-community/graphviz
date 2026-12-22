// Copyright (c) 2026 International Digital Economy Academy
// This program is made available under the terms of the Eclipse Public License 2.0.
// SPDX-License-Identifier: EPL-2.0

///|
fn vnode_positions_from_edges(
  edges : Array[@cgraph.Edge],
  ranks : Map[String, Int32],
  vnode_ranks : Map[String, Int32],
  edge_vnodes : Map[String, Array[String]],
  node_positions : Map[String, Double],
  rank_y : Map[Int32, Double],
) -> Map[String, @geom.Point] {
  let positions : Map[String, @geom.Point] = Map([])
  for edge in edges {
    let vnodes = match edge_vnodes.get(@edge_identity.edge_vnode_key(edge)) {
      Some(list) => list
      None => []
    }
    if vnodes.length() == 0 {
      continue
    }
    let tail = edge.tail().name()
    let head = edge.head().name()
    let tail_rank = match ranks.get(tail) {
      Some(value) => value
      None => continue
    }
    let head_rank = match ranks.get(head) {
      Some(value) => value
      None => continue
    }
    let tail_pos = node_positions.get(tail).unwrap_or_default()
    let head_pos = node_positions.get(head).unwrap_or_default()
    let (low_rank, high_rank, low_pos, high_pos) = if tail_rank <= head_rank {
      (tail_rank, head_rank, tail_pos, head_pos)
    } else {
      (head_rank, tail_rank, head_pos, tail_pos)
    }
    let span = high_rank - low_rank
    if span <= 0 {
      continue
    }
    let span_f = span.to_double()
    for vnode in vnodes {
      let vnode_rank = match vnode_ranks.get(vnode) {
        Some(value) => value
        None => continue
      }
      let t = (vnode_rank - low_rank).to_double() / span_f
      let pos_x = low_pos + (high_pos - low_pos) * t
      let pos_y = rank_y.get(vnode_rank).unwrap_or_default()
      positions[vnode] = { x: pos_x, y: pos_y, }
    }
  }
  positions
}

///|
/// Graphviz parity: final node position projection maps x/y by graph node list
/// order and defaults missing coordinates to 0.0 exactly as before.
fn build_node_positions_map(
  nodes : Array[@cgraph.Node],
  x_positions : Map[String, Double],
  y_positions : Map[String, Double],
) -> Map[String, @geom.Point] {
  let positions : Map[String, @geom.Point] = Map([])
  for node in nodes {
    let name = node.name()
    let pos_x = x_positions.get(name).unwrap_or_default()
    let pos_y = y_positions.get(name).unwrap_or_default()
    positions[name] = { x: pos_x, y: pos_y, }
  }
  positions
}

///|
/// Graphviz parity: vnode output positions are either direct xpos/rank pairs
/// (when xpos consumed vnode graph) or endpoint-interpolated fallback.
/// Do not change behavior without updating fixtures/tests.
priv struct VnodePositionsInput {
  use_vnodes_for_xpos : Bool
  vnode_ranks : Map[String, Int32]
  x_positions : Map[String, Double]
  rank_y : Map[Int32, Double]
  fallback_fn : () -> Map[String, @geom.Point]
}

///|
/// Graphviz parity: vnode output positions keep direct-vnode projection and
/// fallback projection branch order aligned with Graphviz.
fn build_vnode_positions(
  input : VnodePositionsInput,
) -> Map[String, @geom.Point] {
  if input.use_vnodes_for_xpos {
    let positions : Map[String, @geom.Point] = Map([])
    for name, rank in input.vnode_ranks {
      let pos_x = input.x_positions.get(name).unwrap_or_default()
      let pos_y = input.rank_y.get(rank).unwrap_or_default()
      positions[name] = { x: pos_x, y: pos_y, }
    }
    positions
  } else {
    (input.fallback_fn)()
  }
}

///|
priv struct ClusterBoundaryXOutput {
  cluster_ln_x : Map[String, Double]
  cluster_rn_x : Map[String, Double]
}

///|
/// Graphviz parity: cluster x bounds are derived from ln/rn constraint nodes.
/// Do not change behavior without updating fixtures/tests.
priv struct ClusterBoundaryXInput {
  has_clusters : Bool
  x_positions : Map[String, Double]
  is_cluster_boundary : (String) -> Bool
  boundary_cluster_key : (String) -> String?
  is_left_boundary : (String) -> Bool
}

///|
/// Graphviz parity: cluster boundary projection keeps boundary-node filtering
/// and key mapping stable before writing ln/rn x maps.
fn build_cluster_boundary_x(
  input : ClusterBoundaryXInput,
) -> ClusterBoundaryXOutput {
  let cluster_ln_x : Map[String, Double] = Map([])
  let cluster_rn_x : Map[String, Double] = Map([])
  if !input.has_clusters {
    return { cluster_ln_x, cluster_rn_x, }
  }
  for name, pos_x in input.x_positions {
    if !(input.is_cluster_boundary)(name) {
      continue
    }
    match (input.boundary_cluster_key)(name) {
      Some(cluster_key) =>
        if (input.is_left_boundary)(name) {
          cluster_ln_x[cluster_key] = pos_x
        } else {
          cluster_rn_x[cluster_key] = pos_x
        }
      None => ()
    }
  }
  { cluster_ln_x, cluster_rn_x, }
}

///|
/// Graphviz parity: final Stage D output payload keeps node/vnode projection
/// maps and cluster boundary x-extents grouped for one return object.
pub struct PositionOutputMaps {
  positions : Map[String, @geom.Point]
  vnode_positions : Map[String, @geom.Point]
  cluster_ln_x : Map[String, Double]
  cluster_rn_x : Map[String, Double]
}

///|
/// Graphviz parity: final output pipeline input keeps the base output-map
/// source bundle grouped at one assembly boundary.
pub(all) struct PositionOutputPipelineInput {
  has_clusters : Bool
  graph : @cgraph.Graph
  nodes : Array[@cgraph.Node]
  edges : Array[@cgraph.Edge]
  ranks : Map[String, Int32]
  x_positions : Map[String, Double]
  y_positions : Map[String, Double]
  rank_y : Map[Int32, Double]
  use_vnodes_for_xpos : Bool
  vnode_ranks : Map[String, Int32]
  edge_vnodes : Map[String, Array[String]]
}

///|
/// Graphviz parity: final output pipeline keeps boundary capture and vnode
/// projection in fixed order.
/// Do not change behavior without updating fixtures/tests.
pub fn build_position_output_pipeline(
  input : PositionOutputPipelineInput,
) -> PositionOutputMaps {
  // Graphviz parity: cluster x bounds are derived from ln/rn constraint nodes.
  let cluster_names : Map[String, Bool] = Map([])
  if input.has_clusters {
    @cluster_graph.collect_cluster_names(input.graph, cluster_names)
  }
  let cluster_boundary_x = build_cluster_boundary_x({
    has_clusters: input.has_clusters && cluster_names.length() > 0,
    x_positions: input.x_positions,
    is_cluster_boundary: name => {
      @cluster_identity.is_cluster_boundary_name(name)
    },
    boundary_cluster_key: name => {
      @cluster_identity.cluster_key_from_boundary(name, cluster_names)
    },
    is_left_boundary: name => {
      @cluster_identity.is_cluster_left_boundary_name(name)
    },
  })
  // Let the final bounding-box translation handle normalization, matching Graphviz.
  let vnode_positions = build_vnode_positions({
    use_vnodes_for_xpos: input.use_vnodes_for_xpos,
    vnode_ranks: input.vnode_ranks,
    x_positions: input.x_positions,
    rank_y: input.rank_y,
    fallback_fn: () => {
      vnode_positions_from_edges(
        input.edges,
        input.ranks,
        input.vnode_ranks,
        input.edge_vnodes,
        input.x_positions,
        input.rank_y,
      )
    },
  })
  let positions = build_node_positions_map(
    input.nodes,
    input.x_positions,
    input.y_positions,
  )
  {
    positions,
    vnode_positions,
    cluster_ln_x: cluster_boundary_x.cluster_ln_x,
    cluster_rn_x: cluster_boundary_x.cluster_rn_x,
  }
}
