@tool
extends Resource
class_name UpgradeQuestion

## One question per station. Select this resource in the Inspector to edit it.
@export_enum("dash", "double_jump", "air_dash") var skill: String = "dash"
@export var skill_title: String = "DASH"
@export_multiline var question: String = "Hạ bao nhiêu quái để nạp đầy thanh năng lượng F?"
@export var answers: PackedStringArray = ["1 quái", "2 quái", "5 quái", "10 quái"]:
	set(value):
		var count_changed := answers.size() != value.size()
		answers = value
		# Typing only changes text: rebuilding the Inspector here steals focus.
		# Refresh its answer-index range only when choices are added/removed.
		if count_changed:
			correct_answer = clampi(correct_answer, 1, maxi(1, answers.size()))
			notify_property_list_changed()
## Answer number starts at 1 (1 = A, 2 = B, etc.).
@export_range(1, 8) var correct_answer: int = 3:
	set(value):
		correct_answer = clampi(value, 1, maxi(1, answers.size()))
@export_multiline var success_message: String = "Đã mở khóa Dash! Bấm nhanh hai lần trái hoặc phải để lướt."

func is_valid() -> bool:
	return skill in ["dash", "double_jump", "air_dash"] and not question.strip_edges().is_empty() and answers.size() >= 2 and answers.size() <= 8 and correct_answer >= 1 and correct_answer <= answers.size()

func _validate_property(property: Dictionary) -> void:
	if property.name == "correct_answer":
		property.hint_string = "1,%d,1" % maxi(1, answers.size())

func validation_message() -> String:
	if correct_answer < 1 or correct_answer > answers.size():
		return "Câu hỏi có %d lựa chọn nhưng đáp án đúng đang là %d. Hãy chỉnh Correct Answer từ 1 đến %d trong Question Data." % [answers.size(), correct_answer, answers.size()]
	return "Câu hỏi chưa được cấu hình đầy đủ. Hãy kiểm tra Question Data: kỹ năng, nội dung và 2–8 lựa chọn."
