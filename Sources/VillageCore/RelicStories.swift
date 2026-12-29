/// What happened in the village after each relic turned up. The book shows them only for relics that were found.
/// Nothing here may hint at how another relic is found.
enum RelicStories {
    static let all: [String: (ko: String, en: String)] = [
        "empty_box": (
            ko: "주민들은 상자를 뒤집어도 보고 두드려도 봤어요. 정말로 아무것도 없었어요. 버리기는 아까워서 광장 한쪽에 두었더니, 비 오는 날 새 한 마리가 들어가 쉬었어요. "
            + "그날부터는 아무도 빈 상자라고 부르지 않아요.",
            en: "The villagers turned it over and knocked on every side. There really was nothing in it. "
            + "It seemed a shame to throw it out, so they left it in the square, and one rainy day a bird moved in until the sky cleared. "
            + "Nobody has called it empty since."),
        "screenshot_shell": (
            ko: "귀에 대면 파도 소리 대신 \"찰칵\" 소리가 나요. 주민들은 그 소리가 들릴 때마다 자기도 모르게 자세를 잡아요. 덕분에 요즘 마을에는 허리가 곧은 주민이 늘었어요.",
            en: "Hold it to your ear and you hear a click instead of the sea. "
            + "Every time it clicks, the villagers strike a pose without meaning to. "
            + "Posture in the village has never been better."),
        "untitled_pebble": (
            ko: "주민들이 이름을 지어 주려고 모였어요. 후보가 스무 개나 나왔지만 하나로 정하지 못했어요. 그래서 지나가는 주민이 저마다 부르고 싶은 이름으로 불러요. "
            + "이제는 마을에서 이름이 가장 많은 돌이에요.",
            en: "The villagers held a meeting to name it. They came up with twenty names and couldn't settle on one. "
            + "So everyone who passes calls it whatever they like. No stone in the village has more names."),
        "twin_mirror": (
            ko: "거울 앞에서 손을 흔들면 두 명이 함께 손을 흔들어 줘요. 한 주민은 둘 중 누가 자기인지 한참을 고민했어요. 결국 둘 다에게 인사하고 집에 갔어요.",
            en: "Wave at it and two of you wave back. One villager spent a long time working out which was the real one. "
            + "In the end they said goodnight to both and went home."),
        "tiny_seed": (
            ko: "너무 작아서 심은 자리에 팻말부터 세웠어요. 주민들은 아침마다 들러 물을 한 방울씩만 줘요. 싹이 텄다는 소식에 모두 달려갔는데, 옆자리에 난 풀이었어요. "
            + "그래도 그 풀까지 함께 돌보기로 했어요.",
            en: "It was so small that they put up the sign first. "
            + "Every morning someone stops by to give it a single drop of water. "
            + "When word came that it had sprouted, everyone ran to see, but it was a weed next door. "
            + "They look after the weed now, too."),
        "midnight_lantern": (
            ko: "누가 켜 두었는지는 아무도 몰라요. 늦게까지 연구하던 주민이 이 불빛을 보고 집을 찾아왔어요. 다음 날부터 주민들이 돌아가며 기름을 채워요. 늦는 누군가를 위해서요.",
            en: "Nobody knows who lit it. A villager who had studied far too late followed its light all the way home. "
            + "Since then they take turns filling it with oil, for whoever is late next."),
        "dawn_dew": (
            ko: "해가 뜨면 사라질까 봐 주민들이 작은 양산을 씌워 줬어요. 점심때까지도 이슬은 그대로였어요. 들여다보면 거꾸로 선 마을이 조그맣게 비쳐요. 그 안에서도 누군가 이쪽을 보고 있는 것 같아요.",
            en: "Worried that the sun would take it, the villagers gave it a tiny parasol. "
            + "By lunchtime it was still there. Look closely and you can see the village in it, small and upside down. "
            + "Someone in there seems to be looking back."),
        "sunday_picnic": (
            ko: "주인을 찾으려고 하루 종일 잔디밭에서 기다렸어요. 기다리다 배가 고파진 주민들이 저마다 간식을 가져왔어요. 해 질 무렵에는 그냥 소풍이 되어 있었어요. "
            + "바구니 주인은 아직 나타나지 않았어요.",
            en: "The villagers waited on the lawn all day for its owner. "
            + "They got hungry, and one by one they brought out something to eat. "
            + "By sunset it had turned into a picnic. The owner still hasn't come."),
        "monday_mug": (
            ko: "처음에는 다들 누가 두고 간 컵인 줄 알았어요. 그런데 하루가 지나도 김이 식지 않았어요. 이제 월요일이면 주민들이 컵 옆에 잠깐 모여 손을 녹이고 가요. 마셔 본 주민은 아직 없어요.",
            en: "At first everyone thought someone had left it behind. But a day went by, and it was still steaming. "
            + "Now, on Mondays, the villagers gather around it for a moment to warm their hands. "
            + "No one has dared to take a sip."),
        "payday_coin": (
            ko: "주민들은 금화로 무엇을 살지 저녁 내내 이야기했어요. 새 지붕, 새 수레, 커다란 케이크까지 나왔어요. 그런데 이야기하는 동안이 너무 즐거워서 쓰지 않기로 했어요. "
            + "금화는 지금도 다음 계획을 기다려요.",
            en: "The villagers talked all evening about how to spend it. A new roof, a new cart, an enormous cake. "
            + "The talking was so much fun that they decided to keep the coin. It is still waiting for the next plan."),
        "paper_boat": (
            ko: "연못을 한 바퀴 도는 데 꼬박 하루가 걸려요. 급한 주민은 답답해하다가도 어느새 옆에 앉아 구경해요. 배에는 작은 글씨가 빼곡한데, 끝까지 읽은 주민은 없어요. "
            + "읽다 보면 배가 떠내려가거든요.",
            en: "It takes a whole day to sail once around the pond. "
            + "Villagers in a hurry sigh at it, then find themselves sitting down to watch. "
            + "It is covered in tiny writing that no one has ever finished. It always drifts off before the end."),
        "polaroid_frame": (
            ko: "사진 속 풍경이 어디인지를 두고 주민마다 말이 달라요. 누구는 고향이라 하고, 누구는 꿈에서 봤다고 해요. 그래서 액자 밑에 \"어딘가 좋은 곳\"이라고 적어 두었어요.",
            en: "No two villagers agree on where the photo was taken. One says it's their hometown. "
            + "Another saw it in a dream. So the label underneath reads \"Somewhere nice.\""),
        "cassette_tape": (
            ko: "노래는 늘 같은 자리에서 한 번 늘어져요. 처음 듣는 주민은 고장인 줄 알고 놀라요. 이제는 그 부분에서 다 같이 천천히 걸어요. 음악 연구동에서는 고치지 말자고 결정했어요.",
            en: "The song always slows down in the same place. Newcomers think it's broken. "
            + "Everyone else just walks a little slower until it passes. The music researchers have voted not to fix it."),
        "dust_bunny": (
            ko: "빗자루만 보면 구석으로 숨어요. 주민들은 청소할 때마다 \"잠깐만 비켜 줄래?\" 하고 먼저 말을 걸어요. 그러면 폴짝 뛰어 옆 칸으로 옮겨 가요. 지나간 자리에는 먼지가 조금 더 남아요.",
            en: "It dives into a corner at the sight of a broom. "
            + "So the villagers always ask first: \"Could you scoot over for a second?\" It hops one spot to the side. "
            + "Wherever it has been, there is slightly more dust."),
        "ancient_scroll": (
            ko: "역사 연구동 주민들이 숨을 죽이고 두루마리를 펼쳤어요. 며칠을 매달려 첫 줄을 읽어 냈어요. \"나중에 정리할 것\"이라고 적혀 있었어요. "
            + "주민들은 고개를 끄덕이고 조심스럽게 다시 말아 두었어요.",
            en: "The history researchers held their breath as they unrolled it. "
            + "After days of work, they could read the first line. It said, \"Sort this out later.\" "
            + "They nodded and carefully rolled it back up."),
        "giants_burden": (
            ko: "거인은 짐을 내려놓고 한참 숨을 고르더니, 물 한 잔만 마시고 돌아갔어요. 무엇이 들었는지 물었지만 거인도 모른다고 했어요. 주민 여럿이 매달려도 매듭은 풀리지 않았어요. "
            + "지금은 다리 아픈 주민이 기대어 쉬는 자리가 됐어요.",
            en: "The giant put it down, caught their breath, drank one glass of water and went home. "
            + "Asked what was inside, the giant didn't know either. "
            + "The whole village pulled at the knot, and it didn't budge. These days it's where tired legs take a rest."),
        "expedition_supplies": (
            ko: "상자에는 마른 빵과 지도, 짝이 안 맞는 양말이 들어 있었어요. 지도에는 길보다 낙서가 더 많았어요. 가장 크게 그려진 것은 우리 마을이었어요. "
            + "옆에는 \"돌아갈 곳\"이라고 적혀 있었어요.",
            en: "Inside were some dry bread, a map and socks that didn't match. "
            + "The map had more doodles on it than roads. The biggest drawing was of our village. "
            + "Next to it, someone had written, \"The place to come back to.\""),
        "last_word_quill": (
            ko: "이 깃펜으로 쓰면 어떤 글이든 끝이 나요. 편지를 미루던 주민이 빌려 가서 하룻밤 만에 답장을 마쳤어요. 다만 일기를 쓸 때는 조심해야 해요. 하루가 너무 일찍 끝난 기분이 들거든요.",
            en: "Whatever you write with it gets finished. "
            + "A villager who had been putting off a letter borrowed it and had a reply done by morning. "
            + "Just be careful with diaries. The day tends to feel over a little too soon."),
        "faded_album": (
            ko: "얼굴은 흐릿해졌지만 웃고 있다는 건 알 수 있어요. 주민들은 한 장씩 넘기며 모르는 사람들의 하루를 상상해요. 맨 뒤에는 빈자리가 몇 장 남아 있었어요. "
            + "거기에는 마을 사진을 붙이기로 했어요.",
            en: "The faces have faded, but you can tell they're smiling. "
            + "The villagers turn the pages and imagine the days of people they never met. "
            + "A few pages at the back were empty. They're saving those for pictures of the village."),
        "treasure_chest": (
            ko: "열쇠가 없어서 마을의 열쇠를 전부 모아 하나씩 꽂아 봤어요. 상자는 열리지 않았지만, 잃어버린 줄 알았던 창고 열쇠를 찾았어요. 주민들은 그 정도면 보물이라고 생각했어요.",
            en: "There was no key, so the villagers tried every key they had. "
            + "The chest stayed shut, but the long-lost key to the storeroom turned up. "
            + "They agreed that was treasure enough."),
        "hoarders_wagon": (
            ko: "수집가는 물건마다 사연이 있다며 하나도 버리지 못했어요. 주민들이 차를 내오고 사연을 끝까지 들어 줬어요. 이야기를 다 마친 수집가는 수레를 두고 가벼운 걸음으로 떠났어요. "
            + "이제 그 사연은 마을이 기억해요.",
            en: "Everything on it had a story, so the collector could never let any of it go. "
            + "The villagers made tea and listened to every last one. "
            + "When the stories were done, the collector left the wagon and walked away with a lighter step. "
            + "The village remembers them now."),
        "moonlit_festival": (
            ko: "가면을 쓰면 아무도 못 알아볼 거라고 다들 믿었어요. 하지만 걸음걸이만 봐도 누군지 금방 알 수 있었어요. 그래도 모두 모르는 척 춤을 청했어요. 그날 처음 이야기를 나눈 주민도 있었대요.",
            en: "Everyone was sure that no one would recognize them behind a mask. "
            + "One look at how they walked was enough. "
            + "Still, they all pretended not to know and asked each other to dance. "
            + "Some of them had never spoken before that night."),
        "time_capsule": (
            ko: "뚜껑에는 \"아직 열지 마세요\"라고 적혀 있었어요. 주민들은 언제까지인지 몰라 회의를 열었어요. 결론은 \"아직\"이었어요. 대신 해마다 한 번씩 모여 안에 무엇이 있을지 맞혀 봐요.",
            en: "The lid said, \"Do not open yet.\" Nobody knew how long that meant, so the villagers held a meeting. "
            + "They decided on \"not yet.\" Once a year they get together and guess what's inside."),
        "endless_manuscript": (
            ko: "마지막 장을 넘기면 어느새 한 장이 더 있어요. 한 주민이 밤새 읽고 드디어 끝났다고 외쳤지만, 아침이 되자 뒷이야기가 이어져 있었어요. "
            + "요즘은 저녁마다 광장에서 한 장씩 소리 내어 읽어요. 끝나지 않아서 다행이라고 말하는 주민도 있어요.",
            en: "Turn the last page and there is always one more. "
            + "A villager read all night and shouted that it was finally over, but by morning the story had gone on. "
            + "Now they read one page aloud in the square each evening. Some are glad it never ends."),
        "great_cleanup": (
            ko: "그날은 온 마을의 창문이 열려 있었어요. 주민들은 짐을 나르느라 바빴고, 해가 질 무렵에야 허리를 폈어요. 마을이 이렇게 넓었는지 다들 처음 알았대요. "
            + "기념비 앞에는 그날 쓴 빗자루가 지금도 놓여 있어요.",
            en: "Every window in the village was open that day. "
            + "The villagers carried things out until sunset, and only then stood up straight. "
            + "None of them had known the village was so big. The broom they used still leans against the monument."),
        "dragons_hoard": (
            ko: "주민들은 용이 깰까 봐 며칠 동안 발끝으로 걸어 다녔어요. 그러다 한 아이가 재채기를 했고, 용은 눈을 떴다가 몸을 돌려 다시 잤어요. "
            + "알고 보니 용은 보물이 아니라 낮잠 자리를 지키고 있었어요. 겨울이면 그 옆이 마을에서 가장 따뜻해요.",
            en: "For days the villagers went about on tiptoe so as not to wake the dragon. Then a child sneezed. "
            + "The dragon opened one eye, rolled over and went back to sleep. "
            + "It wasn't guarding the treasure at all, only its favorite place to nap. "
            + "In winter, there's no warmer spot in the village."),
        "leap_day_star": (
            ko: "별이 뜬 밤에는 아무도 일찍 자지 않았어요. 주민들은 지붕에 올라가 지난번 별을 봤을 때의 이야기를 나눴어요. 그때 꼬마였던 주민은 어느새 사다리를 잡아 주고 있었어요. "
            + "헤어질 때는 \"다음 별에 또 만나요\" 하고 인사했어요.",
            en: "No one went to bed early the night it appeared. "
            + "The villagers climbed onto the roofs and talked about the last time they had seen it. "
            + "Someone who had been a child back then was now the one holding the ladder. "
            + "\"See you at the next star,\" they said as they parted."),
        "christmas_stocking": (
            ko: "양말 안에는 선물이 하나, 쪽지가 하나 있었어요. 쪽지에는 \"가장 늦게 일어난 주민에게\"라고 적혀 있었어요. "
            + "모두가 서로 먼저 일어났다고 우기는 바람에 선물은 점심때까지 남아 있었어요. 결국 다 함께 풀어서 나눠 가졌어요.",
            en: "Inside were a present and a note. The note said, \"For whoever got up last.\" "
            + "Everyone insisted they had been up first, so the present sat there until lunch. "
            + "In the end they opened it together and shared it."),
        "new_year_bell": (
            ko: "종을 친 주민은 아무도 없었어요. 그런데도 소리는 골목 끝 집까지 고르게 닿았어요. 창문이 하나둘 열리고, 주민들은 잠옷 차림으로 새해 인사를 나눴어요. "
            + "종은 그 뒤로 조용하지만, 귀를 대면 아직 작은 울림이 남아 있어요.",
            en: "No one had rung it. Even so, the sound reached every house, right to the end of the lane. "
            + "Windows opened one by one, and the villagers wished each other a happy new year in their pajamas. "
            + "The bell has been quiet since, but put your ear to it and you can still feel it hum."),
        "friday_13th_phantom": (
            ko: "유령은 누군가를 놀라게 하려고 문 뒤에서 오래 연습했대요. 막상 주민과 눈이 마주치자 먼저 놀라 숨은 건 유령이었어요. 그날 밤 주민들은 문 앞에 작은 등불을 하나 놓아 두었어요. "
            + "다음 날 아침, 등불 옆에 \"고마워요\"라고 적힌 쪽지가 있었어요.",
            en: "The phantom had spent a long time behind the door, practicing how to scare someone. "
            + "Then a villager looked it in the eye, and it was the phantom that jumped and hid. "
            + "That night the villagers left a small lamp by the door. In the morning there was a note beside it. "
            + "It said, \"Thank you.\""),
    ]
}

extension Relic {
    /// nil for a relic whose story has not been written.
    public func story(in language: Language) -> String? {
        guard let story = RelicStories.all[id] else { return nil }
        return language == .ko ? story.ko : story.en
    }

    public var localizedStory: String? { story(in: L10n.language) }
}
