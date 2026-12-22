// Copyright (c) 2026 International Digital Economy Academy
// This program is made available under the terms of the Eclipse Public License 2.0.
// SPDX-License-Identifier: EPL-2.0

///|
/// Edge-label bbox expansion helpers used in final postprocess.

///|
/// Graphviz parity: edge label bbox expansion aligned to refs/graphviz/lib/common/utils.c
/// (addLabelBB/compute_bb) + dotgen/dotsplines.c (updateBB for edge labels).
/// Do not change behavior without updating fixtures/tests.
fn expand_layout_tree_bbox_for_edge_labels(
  text_context~ : @text_layout.Context,
  layout : LayoutTree,
  ranks : Map[String, Int32],
  flat_label_edge_vnodes : Map[String, String],
) -> LayoutTree {
  if !layout.graph.is_root() {
    return layout
  }
  let bbox = @edge_label.expand_bbox_for_edge_labels(text_context~, {
    bbox: layout.bbox,
    edges: layout.edges,
    ranks,
    flat_label_edge_vnodes,
    rankdir: @rankdir.graph_rankdir(layout.graph),
  })
  if bbox == layout.bbox {
    layout
  } else {
    {
      graph: layout.graph,
      bbox,
      label_pos: layout.label_pos,
      nodes: layout.nodes,
      edges: layout.edges,
      subgraphs: layout.subgraphs,
    }
  }
}
