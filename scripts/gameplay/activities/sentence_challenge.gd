class_name SentenceChallengeActivity
extends ActivityBase
## Day 3 Church: the original validated fill-in-the-blank and choose-a-word items.
##
## This mechanic consumes the untouched thirteen challenges from
## data/words/en3vwk_i1_high_frequency.json, so their ids and answer keys stay exactly as
## the curriculum defined them.

func title() -> String:
	return "Sentence Challenge"

func instruction() -> String:
	return "Choose the word that makes the sentence correct."

func prompt(item: Dictionary) -> String:
	return str(item.get("prompt_sentence", ""))

func options(item: Dictionary) -> Array[String]:
	return _string_list(item, "distractors")

func answer(item: Dictionary) -> String:
	return str(item.get("correct_answer", ""))

func check(item: Dictionary, submission: Variant) -> bool:
	return str(submission).to_lower().strip_edges() == answer(item).to_lower().strip_edges()

func hint(item: Dictionary) -> String:
	return "Read the sentence again and ask which word fits the gap."

func retry_feedback(item: Dictionary) -> String:
	return "Not quite. Try reading the sentence with each word out loud."