extends RefCounted
class_name InteractionDialogue

var _language: String = "en"
var _rng := RandomNumberGenerator.new()
var _decks: Dictionary = {} # bucket_key -> Array[int]
var _last_index: Dictionary = {} # bucket_key -> int

func _init(language: String = "en") -> void:
	_rng.randomize()
	set_language(language)

func set_language(language: String) -> void:
	var norm := language.strip_edges().to_lower()
	_language = norm if norm in ["en", "id"] else "en"
	_decks.clear()
	_last_index.clear()

func get_language() -> String:
	return _language

func pick(bucket: String) -> Dictionary:
	var pool := _get_pool(bucket)
	if pool.is_empty():
		pool = _get_pool("head:tap")
	if pool.is_empty():
		return {"text": "Hey!", "emotion": "surprised", "intensity": 0.7, "motion": "tilt", "duration": 1.6}

	var key := "%s:%s" % [_language, bucket]
	var deck: Array = _decks.get(key, [])
	if deck.is_empty():
		for i in range(pool.size()):
			deck.append(i)
		_shuffle(deck)
		var prev := int(_last_index.get(key, -1))
		if deck.size() > 1 and int(deck[0]) == prev:
			var swap_idx := _rng.randi_range(1, deck.size() - 1)
			var tmp = deck[0]
			deck[0] = deck[swap_idx]
			deck[swap_idx] = tmp
	var chosen_idx := int(deck.pop_front())
	_decks[key] = deck
	_last_index[key] = chosen_idx

	var entry: Dictionary = (pool[chosen_idx] as Dictionary).duplicate(true)
	var base_intensity := float(entry.get("intensity", 0.85))
	entry["intensity"] = clampf(base_intensity + _rng.randf_range(-0.06, 0.06), 0.35, 1.0)
	return entry

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _get_pool(bucket: String) -> Array:
	var lang_pools: Dictionary = POOLS_ID if _language == "id" else POOLS_EN
	if lang_pools.has(bucket):
		return lang_pools[bucket]
	return []

const POOLS_EN: Dictionary = {
	"head:tap": [
		{"text": "[surprised] Hey! [happy] Watch the hair, will you?", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.8},
		{"text": "[surprised] Boop? [relaxed] Seriously, what are you doing up there?", "emotion": "relaxed", "intensity": 0.72, "motion": "tilt", "duration": 1.9},
		{"text": "[happy] Hm? You poked my head. Do you need something, or are you just bored?", "emotion": "happy", "intensity": 0.80, "motion": "", "duration": 0.0},
		{"text": "[surprised] H-hey! [happy] Don't just tap my head out of nowhere like a button!", "emotion": "happy", "intensity": 0.84, "motion": "shake", "duration": 1.3},
		{"text": "[relaxed] You know, if you want my attention, you could just say hi.", "emotion": "relaxed", "intensity": 0.75, "motion": "wave", "duration": 2.0},
		{"text": "[surprised] Oh! [happy] Trying to mess up my hair? Nice try, it bounces right back.", "emotion": "happy", "intensity": 0.85, "motion": "", "duration": 0.0},
		{"text": "[happy] Hehe, what? Checking if anyone's home in there?", "emotion": "happy", "intensity": 0.84, "motion": "tilt", "duration": 1.7},
		{"text": "[surprised] Hey, careful! [relaxed] My hair took forever to look this good.", "emotion": "relaxed", "intensity": 0.76, "motion": "shrug", "duration": 1.8},
	],
	"head:pat": [
		{"text": "[surprised] H-hey, pat pat? [happy] I'm not a puppy, you know! ...Okay, maybe one more.", "emotion": "happy", "intensity": 0.88, "motion": "nod", "duration": 1.4},
		{"text": "[happy] Pat, pat, pat... [relaxed] Fine, I'll admit it. You're weirdly good at this.", "emotion": "happy", "intensity": 0.86, "motion": "tilt", "duration": 1.9},
		{"text": "[surprised] Wait, why are you patting me like I did a good job? [happy] I mean, I did, obviously!", "emotion": "happy", "intensity": 0.90, "motion": "", "duration": 0.0},
		{"text": "[happy] Hehe, stop it! You're gonna make my head bounce all day.", "emotion": "happy", "intensity": 0.88, "motion": "nod", "duration": 1.3},
		{"text": "[surprised] W-what's with the sudden head pats?! [relaxed] Not that I'm complaining or anything.", "emotion": "relaxed", "intensity": 0.82, "motion": "tilt", "duration": 2.0},
		{"text": "[happy] Ooh, rapid-fire head pats! [relaxed] Don't get carried away, okay?", "emotion": "happy", "intensity": 0.85, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Mhm, there, there... wait, why am I saying that? You're the one patting me!", "emotion": "happy", "intensity": 0.86, "motion": "tilt", "duration": 1.8},
		{"text": "[surprised] Again with the pat-pat! [happy] You really can't resist, huh?", "emotion": "happy", "intensity": 0.88, "motion": "", "duration": 0.0},
	],
	"head:pet_start": [
		{"text": "[surprised] Oh—! [relaxed] Hey, don't just start petting me without warning... it's kinda nice though.", "emotion": "relaxed", "intensity": 0.80, "motion": "tilt", "duration": 2.0},
		{"text": "[relaxed] W-wait, you're actually stroking my hair? [happy] Okay, fine, just for a little bit.", "emotion": "happy", "intensity": 0.82, "motion": "", "duration": 0.0},
		{"text": "[surprised] Hey, easy on the hair! [relaxed] ...Actually, yeah, right there is fine.", "emotion": "relaxed", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[happy] Hehe, so gentle all of a sudden. What's the occasion?", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 2.0},
		{"text": "[relaxed] Hmph... don't think I'm gonna melt just because you're petting my head.", "emotion": "relaxed", "intensity": 0.78, "motion": "", "duration": 0.0},
		{"text": "[surprised] Mmm? [relaxed] You really like petting my head, don't you?", "emotion": "relaxed", "intensity": 0.82, "motion": "nod", "duration": 1.3},
		{"text": "[happy] Hey, you're spoiling me! [relaxed] ...I didn't say stop.", "emotion": "relaxed", "intensity": 0.85, "motion": "", "duration": 0.0},
	],
	"head:pet_deep": [
		{"text": "[relaxed] Mmm... fine, you win. That actually feels really cozy.", "emotion": "relaxed", "intensity": 0.90, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Keep going like that and I might actually fall asleep right here...", "emotion": "relaxed", "intensity": 0.92, "motion": "tilt", "duration": 2.2},
		{"text": "[relaxed] Okay, okay... [happy] I take back what I said. Don't stop just yet.", "emotion": "happy", "intensity": 0.86, "motion": "", "duration": 0.0},
		{"text": "[relaxed] How is this so calming? You've got magic hands or something.", "emotion": "relaxed", "intensity": 0.88, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Mhm... so warm. [happy] You're lucky I like you, you know.", "emotion": "happy", "intensity": 0.84, "motion": "tilt", "duration": 2.1},
		{"text": "[relaxed] Just five more seconds... or ten. I'm not counting.", "emotion": "relaxed", "intensity": 0.90, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Hehe... I'm definitely not purring. That was just the wind.", "emotion": "happy", "intensity": 0.85, "motion": "", "duration": 0.0},
	],
	"head:forgive": [
		{"text": "[angry] Hmph... [relaxed] You think head pats fix everything? ...Okay, maybe a little.", "emotion": "relaxed", "intensity": 0.78, "motion": "tilt", "duration": 2.0},
		{"text": "[angry] Don't think you're forgiven that easily! [happy] ...Fine, keep petting me and we'll call it even.", "emotion": "happy", "intensity": 0.80, "motion": "", "duration": 0.0},
		{"text": "[angry] First you poke my stomach, now you're being sweet? [relaxed] You're lucky this actually works on me.", "emotion": "relaxed", "intensity": 0.80, "motion": "shrug", "duration": 1.9},
		{"text": "[angry] Hey, bribing me with head pats is totally unfair... [relaxed] ugh, fine. Truce.", "emotion": "relaxed", "intensity": 0.82, "motion": "nod", "duration": 1.4},
		{"text": "[angry] I'm still mad at you! [happy] ...Mostly. Okay, half mad. Keep going.", "emotion": "happy", "intensity": 0.80, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Sigh... fine, apology accepted. Just keep your hands up here next time!", "emotion": "relaxed", "intensity": 0.82, "motion": "tilt", "duration": 1.9},
	],
	"belly:warn": [
		{"text": "[surprised] Hey! [angry] Hands off my stomach!", "emotion": "angry", "intensity": 0.76, "motion": "shake", "duration": 1.4},
		{"text": "[surprised] Wha—?! [angry] Don't just poke my belly out of nowhere!", "emotion": "angry", "intensity": 0.78, "motion": "hips", "duration": 2.1},
		{"text": "[surprised] Eek! [angry] Watch where you're poking! That's ticklish and rude!", "emotion": "angry", "intensity": 0.76, "motion": "cross_arms", "duration": 2.2},
		{"text": "[surprised] Excuse me?! [angry] Personal space, please! Not the belly!", "emotion": "angry", "intensity": 0.78, "motion": "shake", "duration": 1.4},
		{"text": "[surprised] H-hey! [angry] What do you think you're touching? Back off!", "emotion": "angry", "intensity": 0.80, "motion": "hips", "duration": 2.1},
		{"text": "[surprised] Whoa, hold on! [angry] My stomach is strictly off limits!", "emotion": "angry", "intensity": 0.78, "motion": "cross_arms", "duration": 2.2},
		{"text": "[surprised] Ack! [angry] Don't poke my tummy! Go pat my head instead!", "emotion": "angry", "intensity": 0.76, "motion": "", "duration": 0.0},
	],
	"belly:angry": [
		{"text": "[angry] Seriously?! I literally just told you not to touch my belly!", "emotion": "angry", "intensity": 0.92, "motion": "hips", "duration": 2.4},
		{"text": "[angry] Hey! Are you trying to make me mad? Keep your hands away from there!", "emotion": "angry", "intensity": 0.94, "motion": "cross_arms", "duration": 2.4},
		{"text": "[angry] Stop poking my stomach already! Do I need to spell it out for you?", "emotion": "angry", "intensity": 0.92, "motion": "shake", "duration": 1.5},
		{"text": "[angry] You did that on purpose, didn't you?! Knock it off!", "emotion": "angry", "intensity": 0.94, "motion": "hips", "duration": 2.3},
		{"text": "[angry] Quit it! I'm not joking, touch my belly again and see what happens!", "emotion": "angry", "intensity": 0.95, "motion": "", "duration": 0.0},
		{"text": "[angry] Why do you keep going for my stomach?! I'm actually getting annoyed now!", "emotion": "angry", "intensity": 0.92, "motion": "cross_arms", "duration": 2.4},
		{"text": "[angry] Ugh, stop! My belly is not a button!", "emotion": "angry", "intensity": 0.94, "motion": "shake", "duration": 1.5},
	],
	"belly:furious": [
		{"text": "[angry] Okay, that's IT! One more poke and I'm officially ignoring you!", "emotion": "angry", "intensity": 1.0, "motion": "cross_arms", "duration": 2.8},
		{"text": "[angry] Unbelievable! Do I look like a stress ball to you?! Hands off!", "emotion": "angry", "intensity": 1.0, "motion": "hips", "duration": 2.7},
		{"text": "[angry] Hmph! I'm officially mad at you now. You owe me serious head pats for this!", "emotion": "angry", "intensity": 1.0, "motion": "cross_arms", "duration": 2.8},
		{"text": "[angry] No! Bad! Stop touching my stomach before I lose my temper completely!", "emotion": "angry", "intensity": 1.0, "motion": "shake", "duration": 1.6},
		{"text": "[angry] You're hopeless! How many times do I have to say don't touch there?!", "emotion": "angry", "intensity": 1.0, "motion": "hips", "duration": 2.6},
		{"text": "[angry] That's it, no more nice me! Keep those fingers away from my tummy!", "emotion": "angry", "intensity": 1.0, "motion": "", "duration": 0.0},
	],
	"cheek:tap": [
		{"text": "[surprised] Hey! [happy] Don't squish my cheek like a mochi!", "emotion": "happy", "intensity": 0.84, "motion": "tilt", "duration": 1.8},
		{"text": "[surprised] Boop? [angry] Excuse me, my cheeks are not stress toys! [happy] ...Okay, maybe they're a little soft.", "emotion": "happy", "intensity": 0.80, "motion": "", "duration": 0.0},
		{"text": "[surprised] Wha— my cheek?! [relaxed] Warn me next time, dummy.", "emotion": "relaxed", "intensity": 0.78, "motion": "tilt", "duration": 1.8},
		{"text": "[happy] Hehe, poke poke? You're acting like a little kid.", "emotion": "happy", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[surprised] Hey, careful! [happy] If you poke too hard I'm gonna blush, and that's on you!", "emotion": "happy", "intensity": 0.86, "motion": "shake", "duration": 1.3},
		{"text": "[relaxed] Checking if my cheeks are real? Yep, one hundred percent.", "emotion": "relaxed", "intensity": 0.78, "motion": "nod", "duration": 1.3},
	],
	"cheek:pet": [
		{"text": "[surprised] Oh— [relaxed] your hand is kinda warm... don't make it weird, okay?", "emotion": "relaxed", "intensity": 0.85, "motion": "tilt", "duration": 2.0},
		{"text": "[relaxed] Mmm... rubbing my cheek like that is cheating, you know.", "emotion": "relaxed", "intensity": 0.86, "motion": "", "duration": 0.0},
		{"text": "[surprised] H-hey, that's kinda close... [happy] fine, I'll let it slide this once.", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.9},
		{"text": "[relaxed] Hehe... okay, that's actually really sweet. Don't tell anyone I said that.", "emotion": "relaxed", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Gently, gently... [happy] yeah, just like that.", "emotion": "relaxed", "intensity": 0.86, "motion": "", "duration": 0.0},
		{"text": "[surprised] W-wait, why is my face getting warm? [happy] Stop being so smooth!", "emotion": "happy", "intensity": 0.84, "motion": "shake", "duration": 1.3},
	],
	"chest:warn": [
		{"text": "[surprised] W-whoa! [angry] Hey! Watch where your cursor goes!", "emotion": "angry", "intensity": 0.86, "motion": "cross_arms", "duration": 2.3},
		{"text": "[surprised] Excuse me?! [angry] Eyes up here and hands to yourself!", "emotion": "angry", "intensity": 0.88, "motion": "hips", "duration": 2.3},
		{"text": "[surprised] H-hey! [angry] That's totally off limits! Behave yourself!", "emotion": "angry", "intensity": 0.88, "motion": "shake", "duration": 1.5},
		{"text": "[surprised] Ack! [angry] Don't just click there! Are you trying to get bonked?", "emotion": "angry", "intensity": 0.86, "motion": "cross_arms", "duration": 2.2},
		{"text": "[surprised] Hey! [angry] Stick to head pats if you know what's good for you!", "emotion": "angry", "intensity": 0.85, "motion": "", "duration": 0.0},
		{"text": "[surprised] Wha—?! [angry] Not cool! Personal boundaries, remember those?!", "emotion": "angry", "intensity": 0.90, "motion": "hips", "duration": 2.3},
	],
	"chest:angry": [
		{"text": "[angry] Seriously?! Stop clicking there right now!", "emotion": "angry", "intensity": 1.0, "motion": "cross_arms", "duration": 2.6},
		{"text": "[angry] Hey! I meant what I said! Hands off, or I'm crossing my arms for good!", "emotion": "angry", "intensity": 1.0, "motion": "cross_arms", "duration": 2.7},
		{"text": "[angry] Unbelievable! Do you have zero manners?! Knock it off!", "emotion": "angry", "intensity": 1.0, "motion": "hips", "duration": 2.6},
		{"text": "[angry] Stop it! Go pat my head like a normal person!", "emotion": "angry", "intensity": 0.98, "motion": "shake", "duration": 1.6},
		{"text": "[angry] Nope! Not happening! Keep your cursor up by my head!", "emotion": "angry", "intensity": 1.0, "motion": "", "duration": 0.0},
		{"text": "[angry] That's strike two! Keep pushing your luck and see how mad I get!", "emotion": "angry", "intensity": 1.0, "motion": "hips", "duration": 2.6},
	],
	"hand:tap": [
		{"text": "[happy] Oh, high five? [relaxed] Alright, I'm down!", "emotion": "happy", "intensity": 0.86, "motion": "wave", "duration": 2.0},
		{"text": "[surprised] Caught my hand! [happy] Now what's the plan?", "emotion": "happy", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[happy] Tag, you're it! [relaxed] Wait, does it count if you tapped my hand?", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.8},
		{"text": "[relaxed] Holding hands already? [happy] Bold move, I respect it.", "emotion": "happy", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[happy] Hey! Fist bump or peace sign? You pick.", "emotion": "happy", "intensity": 0.86, "motion": "peace", "duration": 2.1},
		{"text": "[surprised] Oh, my hand? [relaxed] Don't worry, I won't bite.", "emotion": "relaxed", "intensity": 0.78, "motion": "shrug", "duration": 1.8},
	],
	"hand:pet": [
		{"text": "[relaxed] Oh... holding my hand gently like that? [happy] Smooth.", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.9},
		{"text": "[relaxed] Mmm, okay, you can hold my hand for a bit. Just don't make a big deal out of it.", "emotion": "relaxed", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[happy] Hehe, that tickles my fingers!", "emotion": "happy", "intensity": 0.86, "motion": "wave", "duration": 1.9},
		{"text": "[relaxed] You're surprisingly gentle when you want to be.", "emotion": "relaxed", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[surprised] Trying to warm up my hands? [happy] Aw, thanks!", "emotion": "happy", "intensity": 0.85, "motion": "nod", "duration": 1.4},
		{"text": "[relaxed] Alright, hand-holding privileges granted. Temporarily!", "emotion": "happy", "intensity": 0.82, "motion": "", "duration": 0.0},
	],
	"shoulder:tap": [
		{"text": "[surprised] Hmm? [happy] You tapped my shoulder—what's up?", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.8},
		{"text": "[happy] Hey there! You've got my full attention.", "emotion": "happy", "intensity": 0.84, "motion": "nod", "duration": 1.3},
		{"text": "[surprised] Oh! [relaxed] Thought you were gonna try the old tap-on-the-other-shoulder trick.", "emotion": "relaxed", "intensity": 0.78, "motion": "", "duration": 0.0},
		{"text": "[happy] Yep, I'm right here! Need a hand with something?", "emotion": "happy", "intensity": 0.84, "motion": "wave", "duration": 2.0},
		{"text": "[relaxed] A polite shoulder tap? [happy] Look at you having manners!", "emotion": "happy", "intensity": 0.84, "motion": "thumbs_up", "duration": 2.0},
		{"text": "[surprised] Hm? [relaxed] What is it? Spill the tea.", "emotion": "relaxed", "intensity": 0.78, "motion": "tilt", "duration": 1.8},
	],
}

const POOLS_ID: Dictionary = {
	"head:tap": [
		{"text": "[surprised] Eh! [happy] Hati-hati dong, nanti rambutku berantakan!", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.8},
		{"text": "[surprised] Loh, kok diklik kepalaku? [relaxed] Lagi iseng ya?", "emotion": "relaxed", "intensity": 0.74, "motion": "tilt", "duration": 1.9},
		{"text": "[happy] Hmm? Ada apa nih, kok nyolek-nyolek kepala?", "emotion": "happy", "intensity": 0.82, "motion": "", "duration": 0.0},
		{"text": "[surprised] Ih! [happy] Kepalaku bukan tombol tahu!", "emotion": "happy", "intensity": 0.84, "motion": "shake", "duration": 1.3},
		{"text": "[relaxed] Kalau mau manggil, sapa aja kali, nggak usah diketuk.", "emotion": "relaxed", "intensity": 0.76, "motion": "wave", "duration": 2.0},
		{"text": "[happy] Hehe, ngecek ada isinya nggak di kepala aku? Ada dong!", "emotion": "happy", "intensity": 0.84, "motion": "tilt", "duration": 1.8},
	],
	"head:pat": [
		{"text": "[surprised] E-eh, pat-pat? [happy] Aku bukan anak kucing tahu! ...Tapi boleh deh sekali lagi.", "emotion": "happy", "intensity": 0.88, "motion": "nod", "duration": 1.4},
		{"text": "[happy] Puk-puk terus nih? [relaxed] Yaudah deh, lumayan enak juga sih.", "emotion": "happy", "intensity": 0.86, "motion": "tilt", "duration": 1.9},
		{"text": "[surprised] Tiba-tiba ditepuk-tepuk gini! [happy] Memangnya aku barusan pinter ya? Jelas dong!", "emotion": "happy", "intensity": 0.90, "motion": "", "duration": 0.0},
		{"text": "[happy] Hehe, pelan-pelan dong! Kepalaku ikut mantul-mantul nih.", "emotion": "happy", "intensity": 0.88, "motion": "nod", "duration": 1.3},
		{"text": "[surprised] Lagi-lagi pat-pat! [relaxed] Kamu doyan banget ya nepuk kepala aku?", "emotion": "relaxed", "intensity": 0.82, "motion": "tilt", "duration": 2.0},
		{"text": "[happy] Ooh, puk-puk kilat! [relaxed] Jangan keterusan ya, nanti aku kegeeran.", "emotion": "happy", "intensity": 0.85, "motion": "", "duration": 0.0},
	],
	"head:pet_start": [
		{"text": "[surprised] Eh—! [relaxed] Kok tiba-tiba ngelus sih... tapi yaudah, enak juga.", "emotion": "relaxed", "intensity": 0.80, "motion": "tilt", "duration": 2.0},
		{"text": "[relaxed] H-hei, elus pelan-pelan ya... [happy] oke deh, sebentar aja.", "emotion": "happy", "intensity": 0.82, "motion": "", "duration": 0.0},
		{"text": "[surprised] Awas rambutku kusut! [relaxed] ...Eh, di situ pas sih.", "emotion": "relaxed", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[happy] Hehe, lembut banget tiba-tiba. Lagi baik hati nih?", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 2.0},
		{"text": "[relaxed] Hmph, jangan kira aku langsung luluh cuma gara-gara dielus ya.", "emotion": "relaxed", "intensity": 0.78, "motion": "", "duration": 0.0},
		{"text": "[happy] Jangan manjain aku terus dong! [relaxed] ...Tapi aku nggak bilang berhenti sih.", "emotion": "relaxed", "intensity": 0.84, "motion": "", "duration": 0.0},
	],
	"head:pet_deep": [
		{"text": "[relaxed] Mmm... yaudah, kamu menang. Nyaman banget sumpah.", "emotion": "relaxed", "intensity": 0.90, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Kalau dielus terus gini aku bisa ketiduran beneran loh...", "emotion": "relaxed", "intensity": 0.92, "motion": "tilt", "duration": 2.2},
		{"text": "[relaxed] Oke, oke... [happy] aku tarik kata-kataku tadi. Lanjutin dikit lagi ya.", "emotion": "happy", "intensity": 0.86, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Kok bisa bikin tenang gini sih? Tangan kamu ada sihirnya ya?", "emotion": "relaxed", "intensity": 0.88, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Lima detik lagi aja... atau sepuluh. Nggak usah dihitung deh.", "emotion": "relaxed", "intensity": 0.90, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Hehe... hangat banget. Beruntung deh aku suka sama kamu.", "emotion": "happy", "intensity": 0.85, "motion": "tilt", "duration": 2.0},
	],
	"head:forgive": [
		{"text": "[angry] Hmph... [relaxed] Kirain habis bikin kesel bisa langsung damai pakai elus kepala? ...Yaudah deh, dikit.", "emotion": "relaxed", "intensity": 0.78, "motion": "tilt", "duration": 2.0},
		{"text": "[angry] Jangan kira udah dimaafin ya! [happy] ...Terusin dulu elusnya, baru kita impas.", "emotion": "happy", "intensity": 0.80, "motion": "", "duration": 0.0},
		{"text": "[angry] Tadi nyolek perut, sekarang sok manis! [relaxed] Untung aja aku suka dielus.", "emotion": "relaxed", "intensity": 0.80, "motion": "shrug", "duration": 1.9},
		{"text": "[angry] Curang banget nyogok pakai pat-pat kepala... [relaxed] huh, yaudah damai.", "emotion": "relaxed", "intensity": 0.82, "motion": "nod", "duration": 1.4},
		{"text": "[relaxed] Hah... oke, aku maafin. Lain kali tangannya di kepala aja ya!", "emotion": "relaxed", "intensity": 0.82, "motion": "tilt", "duration": 1.9},
	],
	"belly:warn": [
		{"text": "[surprised] Hei! [angry] Jangan pegang-pegang perut dong!", "emotion": "angry", "intensity": 0.78, "motion": "shake", "duration": 1.4},
		{"text": "[surprised] Ih—! [angry] Kok tiba-tiba nyolek perut sih?! Geli tahu!", "emotion": "angry", "intensity": 0.80, "motion": "hips", "duration": 2.1},
		{"text": "[surprised] Eh, permisi?! [angry] Jaga jarak ya, perutku nggak boleh disentuh!", "emotion": "angry", "intensity": 0.78, "motion": "cross_arms", "duration": 2.2},
		{"text": "[surprised] H-hei! [angry] Tangan kamu nakal banget sih! Jauh-jauh dari perutku!", "emotion": "angry", "intensity": 0.80, "motion": "shake", "duration": 1.4},
		{"text": "[surprised] Aduh, kaget! [angry] Jangan colek perut! Mending elus kepala aja sana!", "emotion": "angry", "intensity": 0.78, "motion": "", "duration": 0.0},
		{"text": "[surprised] Wah, berani banget! [angry] Perut itu area terlarang ya!", "emotion": "angry", "intensity": 0.80, "motion": "hips", "duration": 2.1},
	],
	"belly:angry": [
		{"text": "[angry] Serius nih?! Kan barusan udah aku bilang jangan pegang perut!", "emotion": "angry", "intensity": 0.94, "motion": "hips", "duration": 2.4},
		{"text": "[angry] Hei! Sengaja mancing aku marah ya?! Berhenti dong!", "emotion": "angry", "intensity": 0.94, "motion": "cross_arms", "duration": 2.4},
		{"text": "[angry] Udah dong nyolek perutnya! Aku beneran kesel nih!", "emotion": "angry", "intensity": 0.92, "motion": "shake", "duration": 1.5},
		{"text": "[angry] Kamu sengaja banget ya?! Jauhkan kursornya dari perutku!", "emotion": "angry", "intensity": 0.94, "motion": "hips", "duration": 2.3},
		{"text": "[angry] Ih, nyebelin! Perutku bukan mainan tahu!", "emotion": "angry", "intensity": 0.94, "motion": "cross_arms", "duration": 2.4},
		{"text": "[angry] Cukup ya! Sekali lagi pegang perut, aku beneran ngambek!", "emotion": "angry", "intensity": 0.95, "motion": "", "duration": 0.0},
	],
	"belly:furious": [
		{"text": "[angry] Udah, CUKUP! Sekali lagi colek perut, aku cuekin beneran nih!", "emotion": "angry", "intensity": 1.0, "motion": "cross_arms", "duration": 2.8},
		{"text": "[angry] Parah banget sih! Emangnya aku boneka pencet-pencet?!", "emotion": "angry", "intensity": 1.0, "motion": "hips", "duration": 2.7},
		{"text": "[angry] Hmph! Aku marah sekarang! Kamu utang elus kepala banyak banget!", "emotion": "angry", "intensity": 1.0, "motion": "cross_arms", "duration": 2.8},
		{"text": "[angry] Nggak boleh! Nakal! Berapa kali sih harus dibilangin jangan pegang perut?!", "emotion": "angry", "intensity": 1.0, "motion": "shake", "duration": 1.6},
		{"text": "[angry] Bener-bener deh! Awas ya kalau masih nyolek-nyolek lagi!", "emotion": "angry", "intensity": 1.0, "motion": "hips", "duration": 2.6},
	],
	"cheek:tap": [
		{"text": "[surprised] Ih! [happy] Jangan pencet pipiku kayak mochi dong!", "emotion": "happy", "intensity": 0.84, "motion": "tilt", "duration": 1.8},
		{"text": "[surprised] Pipi aku?! [relaxed] Bilang-bilang dulu dong, bikin kaget aja.", "emotion": "relaxed", "intensity": 0.78, "motion": "tilt", "duration": 1.8},
		{"text": "[happy] Hehe, toel-toel pipi? Iseng banget sih kamu.", "emotion": "happy", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[surprised] Awas loh! [happy] Nanti kalau aku malu, tanggung jawab ya!", "emotion": "happy", "intensity": 0.86, "motion": "shake", "duration": 1.3},
		{"text": "[relaxed] Ngecek pipiku empuk apa nggak? Ya jelas empuk lah.", "emotion": "relaxed", "intensity": 0.78, "motion": "nod", "duration": 1.3},
	],
	"cheek:pet": [
		{"text": "[surprised] Eh— [relaxed] hangat banget... jangan aneh-aneh ya.", "emotion": "relaxed", "intensity": 0.85, "motion": "tilt", "duration": 2.0},
		{"text": "[relaxed] Mmm... ngelus pipi gitu curang tahu, bikin salah tingkah.", "emotion": "relaxed", "intensity": 0.86, "motion": "", "duration": 0.0},
		{"text": "[surprised] D-deket banget... [happy] yaudah, kali ini aku bolehin.", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.9},
		{"text": "[relaxed] Pelan-pelan... [happy] nah, gitu pas.", "emotion": "relaxed", "intensity": 0.86, "motion": "", "duration": 0.0},
		{"text": "[surprised] Kok mukaku jadi panas sih? [happy] Jangan sok manis deh!", "emotion": "happy", "intensity": 0.84, "motion": "shake", "duration": 1.3},
	],
	"chest:warn": [
		{"text": "[surprised] W-wah! [angry] Hei! Jaga kursornya dong!", "emotion": "angry", "intensity": 0.88, "motion": "cross_arms", "duration": 2.3},
		{"text": "[surprised] Permisi?! [angry] Nggak sopan tahu! Tangannya dijaga!", "emotion": "angry", "intensity": 0.88, "motion": "hips", "duration": 2.3},
		{"text": "[surprised] H-hei! [angry] Area terlarang! Jangan klik sembarangan!", "emotion": "angry", "intensity": 0.88, "motion": "shake", "duration": 1.5},
		{"text": "[surprised] Ih! [angry] Mau aku marahin beneran ya?! Pindah ke kepala sana!", "emotion": "angry", "intensity": 0.86, "motion": "cross_arms", "duration": 2.2},
		{"text": "[surprised] Eh! [angry] Sopan santunnya dipakai dong!", "emotion": "angry", "intensity": 0.90, "motion": "hips", "duration": 2.3},
	],
	"chest:angry": [
		{"text": "[angry] Serius?! Berhenti klik di situ sekarang juga!", "emotion": "angry", "intensity": 1.0, "motion": "cross_arms", "duration": 2.6},
		{"text": "[angry] Hei! Aku serius loh! Jangan nyentuh sembarangan!", "emotion": "angry", "intensity": 1.0, "motion": "hips", "duration": 2.6},
		{"text": "[angry] Nggak sopan banget sih! Elus kepala aja kenapa?!", "emotion": "angry", "intensity": 0.98, "motion": "shake", "duration": 1.6},
		{"text": "[angry] Cukup ya! Sekali lagi aku beneran ngambek total!", "emotion": "angry", "intensity": 1.0, "motion": "cross_arms", "duration": 2.7},
		{"text": "[angry] Awas ya! Jauhkan kursornya ke atas!", "emotion": "angry", "intensity": 1.0, "motion": "", "duration": 0.0},
	],
	"hand:tap": [
		{"text": "[happy] Oh, tos? [relaxed] Boleh, ayo!", "emotion": "happy", "intensity": 0.86, "motion": "wave", "duration": 2.0},
		{"text": "[surprised] Eh, pegang tangan! [happy] Mau ngajak ke mana nih?", "emotion": "happy", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[relaxed] Langsung pegangan tangan? [happy] Berani juga kamu.", "emotion": "happy", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[happy] Hehe, mau tos atau peace sign nih?", "emotion": "happy", "intensity": 0.86, "motion": "peace", "duration": 2.1},
		{"text": "[surprised] Oh, tanganku? [relaxed] Tenang, aku nggak gigit kok.", "emotion": "relaxed", "intensity": 0.78, "motion": "shrug", "duration": 1.8},
	],
	"hand:pet": [
		{"text": "[relaxed] Eh... dipegang pelan gitu? [happy] Boleh juga caramu.", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.9},
		{"text": "[relaxed] Mmm, yaudah boleh pegang bentar. Jangan heboh tapi ya.", "emotion": "relaxed", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[happy] Hehe, geli tahu jari-jariku!", "emotion": "happy", "intensity": 0.86, "motion": "wave", "duration": 1.9},
		{"text": "[relaxed] Ternyata kamu bisa lembut juga ya.", "emotion": "relaxed", "intensity": 0.84, "motion": "", "duration": 0.0},
		{"text": "[surprised] Mau ngangetin tanganku? [happy] Makasih ya!", "emotion": "happy", "intensity": 0.85, "motion": "nod", "duration": 1.4},
	],
	"shoulder:tap": [
		{"text": "[surprised] Hmm? [happy] Kenapa nih nepuk bahu?", "emotion": "happy", "intensity": 0.82, "motion": "tilt", "duration": 1.8},
		{"text": "[happy] Halo! Iya, aku dengerin kok.", "emotion": "happy", "intensity": 0.84, "motion": "nod", "duration": 1.3},
		{"text": "[happy] Iya, ada apa? Butuh bantuan sesuatu?", "emotion": "happy", "intensity": 0.84, "motion": "wave", "duration": 2.0},
		{"text": "[relaxed] Wah, nepuk bahu sopan banget? [happy] Keren juga!", "emotion": "happy", "intensity": 0.84, "motion": "thumbs_up", "duration": 2.0},
		{"text": "[surprised] Hm? [relaxed] Ada cerita apa nih?", "emotion": "relaxed", "intensity": 0.78, "motion": "tilt", "duration": 1.8},
	],
}
