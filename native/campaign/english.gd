extends RefCounted
## The ledger stores stable event keys, never localized strings.
const E=preload("episodes.gd")
const NAMES={"courier":"Courier","lika":"Lika","father":"Father","semyon":"Semyon","vera":"Vera","jun":"Jun","ruta":"Ruta","roll":"Return Ticket","runner":"Apprentice"}
const TITLES=["Two mugs","Through the wall","Side B","The window seat","One train, seven times","In the margins","Exchange loop","Another hand","On air","The night shift","Across the canal","One window at a time","One seat left","Under the brass","The shadowless clock","The missing stroke","22:37","Who opened the door","Return Ticket","After the last train"]
const ACTIONS={
	"spool":["Knock twice","Keep quiet"],"under":["Keep the first voice"],"breach":["Compare both voices"],
	"window":["Read line 07"],"listen":["Hold ticket to glass"],"compare":["Name under stamp","Stamp under name"],
	"flat":["Remember the knocks"],"shop":["Play side B"],"work":["Take an impression"],"rooms":["Lika travelled","Her voice travelled"],
	"passenger":["Name Lika","Keep Semyon","Say nothing"],"receiver":["Seven trains","One in seven loops"],
	"reader":["Protect the source","Open the catalogue"],"coach":["Keep the message","Broadcast the knocks"],
	"model":["Open the stub"],"late":["Decode the echo"],"coffee":["File the receipt"],
	"catalogue":["Check the ticket","Check the print"],"archive":["Broadcast","Return it to Lika"],
	"sent":["Check the broadcast"],"sealed":["Check the seal"],"lantern":["Call the crew","Light the shore"],
	"crossing":["Take them aboard","Guide from ashore"],"water":["Listen to the water"],"beacon":["Read the signal"],
	"signal":["One long","Two short"],"ink":["Read the wax"],"amend":["Give a redacted copy"],"count":["Call the roll"],
	"express":["Gardens first","Shipyard first"],"rescue":["Check names"],"lost":["Cover both banks"],
	"shift":["Seat for Lika","Seat for the crew"],"walk":["Listen on the bridge"],
	"press":["From the lamp","From the press"],"mirror":["Reflect the log"],"letter":["Keep the letter"],
	"peal":["Lamp","Clock","Press"],"rift":["Let it go","Keep the evening","Third frequency"],
	"depart":["Ask about the knock"],"stay":["Sit by the window"],"chorus":["Count the voices"],"knock_back":["Knock once"],
	"answer":["Send the reply"],"credits":["Free play"],"visit":["Listen"],"replay":["Close"],"source":["Inspect terminal"]
}
const PRICES={
	"passenger":["Vera gets Lika’s name. Semyon loses his ticket.","Vera gets Semyon’s name. Lika stays off the list.","Vera will leave the line blank."],
	"archive":["Everyone hears the tape. The signature exposes Vera’s source.","Only Lika hears it. The shift must follow the lights."],
	"shift":["The crew stays behind. Without them you lose the shared frequency.","The crew rides. Lika must hold the door."],
	"rift":["Lika stays behind. The city keeps your voice.","Seven minutes with Lika. The others forget again.","Six remember. Orra keeps your voice."]
}

static func title(id: String) -> String:
	return TITLES[E.ORDER.find(id)] if id!="free" else TITLES[-1]

static func hint(d) -> String:
	var m=d.memory
	if m.pick("shift")==0: return "You gave Lika the seat. The crew cannot join the call."
	var missing: Array[String]=[]
	if not m.flag("flat"): missing.append("kitchen knocks")
	if not m.flag("water") and not m.flag("walk"): missing.append("ferry water or bridge footsteps")
	if m.trust("vera")<=0: missing.append("Vera at the Exchange")
	if m.trust("jun")<=0: missing.append("Jun at the lanterns")
	if m.pick("shift")<0: missing.append("seat for the crew")
	return "Still needed · "+", ".join(missing) if missing else "All voices heard"

static func goal(d) -> String:
	var m=d.memory
	if m.locked: return "Damaged or newer save. Writing disabled. Select a different slot."
	var id: String=m.id()
	if id=="answer":
		return ["Ride the monorail again. Knock twice while moving.","Restore North power. Sit at the table in flat 01.","Ride up to the Crown and use the receiver."][m.pick("rift")]
	if id=="free": return "Visit Semyon, Vera, Jun and Ruta again."
	if id=="peal": return "Belfry · "+("press, clock, lamp" if m.pick("press")==1 else "lamp, clock, press")
	if id=="shift": return "Power the promised station, help its crew and restore both lines. Return to Canal."
	if id=="rooms": return "North · Open the drawer in flat 01 and check the workbench in the workshop."
	if id=="breach": return "Restore the same west panel. Look at it again." if m.flag("under") else "North · Enter the stairwell, cut the power, open the lower west panel and listen."
	if id=="coach": return "Listen in the moving coach or at the Exchange door after the ride."
	if id=="catalogue": return ("Exchange · Open gallery stub, select record 6." if m.pick("reader")==1 else "Exchange · Light the reading room. Select record 5.")
	return {"spool":"Listen to the tape by the two cups.","passenger":"North · Seat 07 at M10, then Semyon.","receiver":"Tune three relays. Compare the channels at River Port.","reader":"Aurelia · Find Vera at the Exchange.","archive":"Use the Exchange relay, roof lift and Archive terminal.","lantern":"Xinhai · Meet Jun in the lantern pavilion.","crossing":"Read the ferry lights. Repeat the signal at the landing.","express":"Follow three canal markers, then take the express.","press":"Noctis · Open the workshops. Carry the print back from the press to the lamp.","mirror":"Ride up. Invert the Archive, then align both dome rings.","rift":"Check the witnesses before answering at the Rift.","credits":"Return to the cities."}.get(id,"")

static func line_hint(d, key: String) -> String:
	var event: String=d.opened.event
	if d.confirm>=0:
		if PRICES.has(event): return PRICES[event][d.confirm]
		return "Rewind restores objects. Your answer will stand."
	if d.hint!="":
		return {"signal":"Wrong signal. Check the light pattern on your ticket.","compare":"Check the dry rims of the holes.","receiver":"The same sound repeats on every tape."}.get(event,"Check your position and try again.")
	if key=="spool": return "Two knocks at the warm window. Rewind changes objects. People remember."
	if key in ["rift","shift"]: return hint(d)
	if key in ["peal","front"]: return goal(d)
	if key in ["beacon","shore"]: return "●  ●   Two short" if d.memory.pick("lantern")==1 else "━━━━   One long"
	return ""
