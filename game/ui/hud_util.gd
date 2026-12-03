extends RefCounted


static func place(node: Control, where: String, margin_x: float, margin_y: float,
        font_size: int = 0, color: Color = Color(1, 1, 1)) -> void:
    var alignment := HORIZONTAL_ALIGNMENT_CENTER

    match where:
        "top_center":
            node.anchor_left = 0.5
            node.anchor_right = 0.5
            node.anchor_top = 0.0
            node.anchor_bottom = 0.0
            node.offset_left = margin_x
            node.offset_right = margin_x
            node.offset_top = margin_y
            node.offset_bottom = margin_y
            node.grow_horizontal = Control.GROW_DIRECTION_BOTH
            node.grow_vertical = Control.GROW_DIRECTION_END
        "bottom_center":
            node.anchor_left = 0.5
            node.anchor_right = 0.5
            node.anchor_top = 1.0
            node.anchor_bottom = 1.0
            node.offset_left = margin_x
            node.offset_right = margin_x
            node.offset_top = -margin_y
            node.offset_bottom = -margin_y
            node.grow_horizontal = Control.GROW_DIRECTION_BOTH
            node.grow_vertical = Control.GROW_DIRECTION_BEGIN
        "bottom_left":
            alignment = HORIZONTAL_ALIGNMENT_LEFT
            node.anchor_left = 0.0
            node.anchor_right = 0.0
            node.anchor_top = 1.0
            node.anchor_bottom = 1.0
            node.offset_left = margin_x
            node.offset_right = margin_x
            node.offset_top = -margin_y
            node.offset_bottom = -margin_y
            node.grow_horizontal = Control.GROW_DIRECTION_END
            node.grow_vertical = Control.GROW_DIRECTION_BEGIN
        "bottom_right":
            alignment = HORIZONTAL_ALIGNMENT_RIGHT
            node.anchor_left = 1.0
            node.anchor_right = 1.0
            node.anchor_top = 1.0
            node.anchor_bottom = 1.0
            node.offset_left = -margin_x
            node.offset_right = -margin_x
            node.offset_top = -margin_y
            node.offset_bottom = -margin_y
            node.grow_horizontal = Control.GROW_DIRECTION_BEGIN
            node.grow_vertical = Control.GROW_DIRECTION_BEGIN

    if node is Label:
        var label := node as Label
        label.horizontal_alignment = alignment
        if font_size > 0:
            label.add_theme_font_size_override("font_size", font_size)
        label.add_theme_color_override("font_color", color)
        label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
        label.add_theme_constant_override("outline_size", 4)
