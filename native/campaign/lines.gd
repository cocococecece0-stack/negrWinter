extends RefCounted
## key -> voice, delivery, Russian subtitle, English subtitle.
## No recorded or synthetic dialogue tracks.
const LINES := {
	"spool":["lika","шёпот","Ты опять налил на двоих? Стой. Сейчас за стеной стукнут. Если это я, ты знаешь, сколько раз.","Two cups again? Wait. Someone’s about to knock through the wall. If it’s me, you know how many times."],
	"breach":["courier","сбивчиво","Стену вернул. А стук остался. В проломе было слышно, как я сам объявляю посадку. Я никогда этого не делал.","I put the wall back. I can still hear the knock. Through the gap I heard myself calling passengers aboard. I’ve never done that."],
	"flat":["lika","улыбка","Уронила ложку. Раз. Подняла, стукнула ещё раз. Вот и весь наш пароль. Чай у тебя, наверное, совсем холодный.","I dropped a spoon. Once. Picked it up and tapped again. That was our whole password. Your tea must be stone cold."],
	"work":["semyon","озадаченно","Я сам выбивал эти номера. Билет прокомпостирован. А на жетоне Лики ни одной царапины.","I stamped those numbers myself. The ticket’s been punched. Not a scratch on Lika’s token."],
	"shop":["father","сухо","Ещё одна катушка. Запишите на мой счёт. Да, опять обе стороны. Мне бы только дожить до ответа.","Another reel, please. Put it on my tab. Yes, both sides again. I only need to last until she answers."],
	"rooms":["courier","сосредоточенно","На входе в вагон жетон бы поцарапали. На плёнке — наша кухня. Что кондуктор принял за пассажира?","Boarding would have scratched the token. That’s our kitchen on the tape. What did the conductor mistake for a passenger?"],
	"passenger":["semyon","тихо","Я седьмой раз у этого окна. Если назовёшь её, я найду место в списке. Только список потом уедет на Биржу.","Seventh time at this window. Give me her name and I’ll find a seat on the manifest. But that list goes straight to the Exchange."],
	"familiar":["semyon","узнавание","Два стука. Ты её брат. Могу вписать Лику, но ведь тогда и на Бирже узнают, чьё место осталось пустым.","Two knocks. You’re her brother. I can put Lika down, but the Exchange will know whose seat stayed empty."],
	"receiver":["semyon","настойчиво","На вокзале семь прибытий. Из порта пришёл один ответ. Слушай, как у всех семи машинистов хрустит одно и то же колено.","Seven arrivals at the station. One answer from the port. Listen to all seven drivers cracking the very same knee."],
	"reader":["vera","деловито","Мне принесли две карточки. Вторую я спрятала. Открою шкаф, если договоримся, что будет с подписью.","I was given two cards. I hid the second. We need to agree what happens to the signature before I open the cabinet."],
	"named":["vera","встревоженно","Лика. На всю Биржу одно такое имя. Мне нужно вычеркнуть того, кто выдал мне список. Оставишь подпись?","Lika. The only one on the Exchange. I have to cross out whoever gave me the list. Will you keep the signature?"],
	"coach":["courier","изумление","«Просьба всем выйти». Мой голос. Сосед тянется к двери. У меня в руках микрофон, а я даже рта не открыл.","“Everyone off, please.” My voice. The man beside me reaches for the door. I’m holding the mic. I never opened my mouth."],
	"late":["vera","тревожно","Не успели. Да и пусть. В конце объявления слышно, как ты набираешь воздух. Кто-то заставил вагон говорить за тебя.","Too late. Never mind. At the end I can hear you draw breath. Someone made that carriage speak for you."],
	"catalogue":["vera","быстро","Запись четвёртая. Сначала голос, потом вписали имя. На корешке — две вмятины. Чей след возьмём для Архива?","Record four. First a voice, then a name. Two dents on the spine. Which trace shall we take to the Archive?"],
	"coffee":["vera","смущённо","Кофе на двоих. Чек выдан в 22:38. Я бы не поверила, если бы сама не пролила на него молоко.","Coffee for two. Receipt printed at 22:38. I wouldn’t believe it if I hadn’t spilled milk on it myself."],
	"archive":["lika","решительно","Если откроешь эфир, все узнают, как выйти. И узнают, кто помог. Вернёшь плёнку — придётся вести их без объявления.","Broadcast it and everyone will know the way out. And who helped. Send the reel back and you’ll have to lead them in silence."],
	"sent":["vera","сдержанно","Слышишь, башни отвечают по очереди? На воде тебя тоже услышат. Я остаюсь здесь объяснять свою подпись.","Hear the towers answering in turn? They’ll hear you on the water too. I’m staying to explain my signature."],
	"sealed":["lika","рядом","Твоя плёнка у меня. Я ещё могу говорить с тобой. Ребята с Верфи нас не слышат. Найди им свет.","I have your tape. I can still talk to you. The yard crew can’t hear us. Find them a light."],
	"lantern":["jun","прямо","Голос идёт из города, а лодка в темноте. Дать объявление на весь канал или оставить один огонь для рулевого?","The voice comes from town. The boat’s in the dark. Call out across the canal or keep one lamp for the pilot?"],
	"silent":["jun","торопливо","Вместо объявления — шорох. Не кричи, вода съест слова. Зажги павильон. Из лодки видно его крышу.","Nothing but static. Don’t shout, the water eats words. Light the pavilion. We can see its roof from the boat."],
	"water":["lika","затаив дыхание","Слышишь низкую ноту? Орра плывёт под нами. Когда ударит колокол, подожди, пока она ответит.","Hear the low note? Orra is swimming beneath us. When the bell strikes, wait for her reply."],
	"crossing":["jun","вполголоса","Они считают, что ты их высадил. А я видел, как девушка подпёрла дверь плечом. Ты возьмёшь людей с собой?","They think you put them ashore. I saw a girl brace the door with her shoulder. Will you take them with you?"],
	"express":["jun","перекрикивая шум","Гаснет по вагону. В Садах ждут люди, на Верфи кран держит груз. Кому отдадим первый свет?","One car at a time, going dark. People waiting at the Gardens, cargo on the yard crane. Who gets the first light?"],
	"shift":["lika","устало","В списке осталось одно место. Я держу дверь, пока идут со смены. Братик, если впишешь меня, кто их посчитает?","One seat left. I’m holding the door for the late shift. If you write my name in, who’s going to count them?"],
	"press":["ruta","с усмешкой","Мальчик, это оборот. Фонарь зажигает часы, часы будят пресс. Откуда начнёшь читать оттиск?","Boy, you’re looking at the back. A lamp starts the clock, the clock wakes the press. Where do you start reading a print?"],
	"mirror":["father","срываясь","Две тысячи пятьсот пятьдесят семь. Хотел ещё минуту с дочкой. А в Архиве прибавлялся твой голос. Ты звал людей выйти.","Two thousand five hundred and fifty-seven. I wanted another minute with my girl. Your voice kept piling up in the Archive. You were calling people off."],
	"letter":["father","горько","Там на чеке две чашки. Моя — без сахара. Я тоже был в вагоне. Просто ты каждый раз смотрел в другую дверь.","Two cups on that receipt. Mine was black. I was on the train too. You always watched the other door."],
	"peal":["ruta","мерно","Оттиск читают от конца. Три знака. Дай каждому отзвучать. Ошибёшься — начни с чистого листа.","Read the impression backwards. Three marks. Let each ring out. If you miss one, start with a clean sheet."],
	"rift":["lika","спокойно","Я здесь. Дверь ещё держу. Если время пойдёт дальше, мы можем разминуться. Если останемся — у них снова будет этот вечер.","I’m here. Still holding the door. If time moves on we may miss each other. If we stay, it’s the same evening for all of them."],
	"depart":["semyon","тепло","На табло 22:38. Передо мной пустое кресло. И тут в стекло — тук, тук. Ты слышал?","22:38 on the board. Empty seat in front of me. Then two taps on the glass. Did you hear?"],
	"stay":["lika","смеясь","Ты до сих пор завариваешь слишком крепкий чай. У нас семь минут. На этот раз музыку выберу я.","You still make the tea too strong. We’ve got seven minutes. I get to pick the music this time."],
	"chorus":["ruta","потрясённо","Шесть голосов, а тень одна. Смотри вверх. Она отпустила дверь. Орра уже несёт её над крышами.","Six voices and one shadow. Look up. She’s let go of the door. Orra’s carrying her over the rooftops."],
	"answer":["courier","негромко","Я раньше ждал, когда ты откроешь дверь. Теперь оставлю вторую кружку у окна. Кому-нибудь да пригодится.","I used to wait for you to open the door. I’ll leave the second cup by the window. Somebody will need it."],
	"credits":["roll","титры","Курьер и Лика  ·  Семён и Вера  ·  Цзюнь и Рута\nnegrWinter   /   Час прилива   ·   Экспедиция окончена","The Courier and Lika  ·  Semyon and Vera  ·  Jun and Ruta\nnegrWinter   /   Tide Hour   ·   End of the expedition"]
}
static func text(key: String, language := "ru") -> String:
	return LINES[key][3 if language=="en" else 2]

# Reading cue for subtitles and the recording sheet, never an audio length.
static func duration(key: String) -> float:
	return clampf(float(text(key).length())/15.,2.,14.)
