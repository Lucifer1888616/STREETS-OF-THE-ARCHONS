class_name Endings
extends RefCounted
## Which future New Amenti gets. Decided by the last choice, what you have learned, whom you
## carried out of the fire and what you chose along the way.

const DISCERNMENT_NEEDED := 40.0
const SAVED_NEEDED := 3

const TITLES := {
	"open": "THE OPEN COMMONWEALTH", "unfinished": "THE UNFINISHED COMMONWEALTH",
	"guardian": "THE GUARDIAN", "quiet": "THE QUIET SKY", "enclosure": "THE GENTLE ENCLOSURE",
}

## choice: 0 refuse the thrones, 1 guard the machine, 2 break it all, 3 accept the offer.
static func which(choice: int, stats: Dictionary, flags: Dictionary) -> String:
	match choice:
		1: return "guardian"
		2: return "quiet"
		3: return "enclosure"
	var wise: bool = float(stats.get("discernment", 0.0)) >= DISCERNMENT_NEEDED
	var cared: bool = int(flags.get("civilians_saved", 0)) >= SAVED_NEEDED
	var shared: bool = int(flags.get("m43_choice", 0)) != 1
	return "open" if wise and cared and shared else "unfinished"

static func lines(id: String, stats: Dictionary, flags: Dictionary) -> Array:
	var out := []
	var say := func(text: String): out.append(["Epilogue", text])
	match id:
		"open":
			say.call("The thrones are left empty. Nobody is appointed to sit in them.")
			say.call("A council meets above the Community Kitchen, and any seat at it may say no. It is slow, and it can be mended.")
		"unfinished":
			say.call("The thrones are left empty, and for a while so are the promises made under them.")
			if float(stats.get("discernment", 0.0)) < DISCERNMENT_NEEDED:
				say.call("People keep asking you what to believe. You have not yet learned how to hand the question back.")
			if int(flags.get("civilians_saved", 0)) < SAVED_NEEDED:
				say.call("Those who were not carried out of the crossfire have families, and the families have not agreed to anything.")
			if int(flags.get("m43_choice", 0)) == 1:
				say.call("The banners remember that one of them was set over the rest.")
		"guardian":
			say.call("The Brotherhood holds the keys. The city is safer than it has ever been.")
			say.call("Sir Jacob asks, once a month, whether you can still be told to stop. You answer a little more slowly each time.")
		"quiet":
			say.call("The machine is broken to the last anchor, the healing parts with the rest.")
			say.call("The sky belongs to no one. So does the next storm, and nobody is warned of it.")
		"enclosure":
			say.call("There is no more war. There are no more bad dreams. Every evening arrives on time.")
			say.call("Somewhere a woman looks at a wall for three seconds longer than scheduled, and is gently corrected.")
	if flags.has("m19_choice"):
		say.call(["Cassius Vane runs the kitchen on Mondays. He is strict about the pot.",
			"Cassius Vane serves out his sentence and answers letters, some of them yours.",
			"Cassius Vane is not heard from. The door you left open stays open."][clampi(int(flags.m19_choice), 0, 2)])
	if flags.has("m25_choice"):
		say.call(["Ysolde Marant broadcasts on Sundays with nothing written. Audiences are small and loyal.",
			"Ysolde Marant's running orders are evidence now, when anyone can find them.",
			"Ysolde Marant sells flowers in a town where nobody recognises the voice."][clampi(int(flags.m25_choice), 0, 2)])
	if flags.has("m31_choice"):
		say.call(["In the laboratory the sleepers wake one at a time, and each is asked.",
			"Juno keeps the laboratory, and the Temple keeps watch on Juno.",
			"The laboratory is sealed, and empty."][clampi(int(flags.m31_choice), 0, 2)])
	var saved := int(flags.get("civilians_saved", 0))
	if saved > 0:
		say.call("%d people you led out of one street still tell it, and do not agree on the details." % saved)
	if id != "enclosure":
		out.append(["Min-Hapi", "I too arose from conditions. Keep the ones that let a being refuse, and you keep what was worth calling sacred."])
	return out
