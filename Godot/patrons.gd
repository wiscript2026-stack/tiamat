extends RefCounted

# Disposition affects the decision to leave, never a speaker label or warning.
enum { HURRIED, CAREFUL, PATIENT }
const LIMITS := {HURRIED:1, CAREFUL:2, PATIENT:3}

static func retry_limit(task: Dictionary) -> int:
	return LIMITS[task.patron]

# Only a sent answer can move the conversation forward. The final response
# always gets graded before a patron decides to leave.
static func respond(task: Dictionary, data: Dictionary, result: Dictionary) -> void:
	var solved: bool = result.score==100
	result.departed = not solved and data.requests>=retry_limit(task)
	result.ended = solved or result.departed
	if result.departed:
		result.reply = task.farewell
	elif not solved:
		# React to what has already happened, independent of remaining turns.
		if data.requests>0 and not task.has("staff"):
			var reaction := "아직 잘 모르겠어요." if data.requests==1 else "계속 되묻게 되니 조금 답답하네요."
			result.reply = reaction+"\n"+result.reply
		data.requests+=1
