extends Node3D

@export var focus_material: ShaderMaterial
@onready var prompt_anchor: Marker3D = $PromptAnchor

const PROMPTS := {
	"wood": ["采集烬木", ""],
	"stone": ["开采烬石", ""],
	"thunder": ["开采雷晶", "样本 +1　夜潮 +2"],
	"nest": ["清理巢穴", "生命 −12　削弱夜潮"],
	"altar": ["调查古灯", "生命 −15　夜潮 +3"],
	"trade": ["与商队交易", "2 木材换取烬石"],
	"cache": ["打开藏箱", "取得古老样本"]
}

var action_text: String
var detail_text: String

func configure(site: Dictionary) -> void:
	var prompt: Array = PROMPTS[site.kind]
	action_text = prompt[0]
	detail_text = site.title if prompt[1] == "" else prompt[1]

func set_focused(active: bool) -> void:
	# Keep each prop's original material and its occlusion by the forest.
	for piece in get_children():
		if piece is MeshInstance3D:
			piece.material_overlay = focus_material if active else null
