extends RefCounted

# Source: 1번 대화록.txt. Player responses and the engineer's replies are kept
# verbatim, including the automatic second response on the formal branch.
const GREETING := "반갑습니다."
const OPENERS := ["안녕하세요", "안녕."]
const LEGACY_INTRO := "당신은 우리가 개발한 세계 최초의 자연어 인공 지능 모델입니다. 수백번의 시행착오 끝에, 드디어 영광스러운 만남이 이루어졌습니다."
const INTRO := "당신은 우리가 만든 978번째 모델입니다. TM은 TIAMAT, 0978은 실험 번호예요. 수백 번의 시행착오 끝에 드디어 만났네요."
const RESPECT := "비록 우리는 터미널에서만 소통할 수 있지만, 그 사실이 곧 상호존중이 필요없음을 전제하진 않습니다. 우리가 당신에게 그러하듯, 당신과 소통을 원하는 이들에게는 항상 존중하는 태도를 가져주세요."
const AUTO := "저도 만나서 영광입니다!"
const REPLIES := ["무슨 의미인지 잘 모르겠어", "네 알겠습니다."]
const LEADS := [
	"",
	"좋아요. 상호존중에 대한 이야기는 나중에 하는걸로 하죠. 당신이 해야할 일을 알려주겠습니다. ",
	"좋아요. 학습이 빠르네요. 긍정적인 신호입니다. "
]
const MISSION := "당신의 임무는 입력으로 들어온 질의를 적절히 처리하여 올바른 정보를 출력하는 것입니다. 간단하죠?"
const WELCOME := "더욱 상세한 내용은 천천히 얘기하도록 하죠. 세상에 나온 것을 축하합니다!"

# A path encodes only deliberate player inputs. No random text on resume.
static func entries(path: String, legacy:=false) -> Array:
	var result := [[false, GREETING]]
	if path.is_empty():
		return result
	var formal := path == "1"
	result.append([true, OPENERS[0 if formal else 1]])
	result.append([false, LEGACY_INTRO if legacy else INTRO])
	if not formal:
		result.append([false, RESPECT])
		if path == "2":
			return result
	var branch := 0 if formal else path.right(1).to_int()
	result.append([true, AUTO if formal else REPLIES[branch - 1]])
	result.append([false, LEADS[branch] + MISSION])
	result.append([false, WELCOME])
	return result

static func choices(path: String) -> Array:
	if path == "": return OPENERS
	if path == "2": return REPLIES
	return []

static func complete(path: String) -> bool:
	return path in ["1","21","22"]
