"""All App Store text, one entry per language, with regional differences below.
Tools/make_metadata.py checks the limits and writes Store/.

Keywords are DRAFTS until validated in an App Store keyword tool, and every
language needs a native speaker's read before release.

keywords: one list per custom product page. The listing's keyword field is the
three lists together, which is what lets each page claim its own.
captions: one line per screen, used on the screenshots.
"""

SCREENS = ("home", "cards", "cutout", "night", "welcome", "tools")

# Custom product pages (see Store/ASO.md): (screen, caption) for each slot, and
# where Open leads. "general" keywords stay with the default page.
PAGES = {
    "default": ((("home", "home"), ("cards", "cards"), ("cutout", "cutout"), ("night", "night")), None),
    "match": ((("welcome", "welcome"), ("cards", "cards"), ("cutout", "cutout")), "tyst://match"),
    "sleep": ((("night", "night"), ("home", "home"), ("tools", "tools")), "tyst://night"),
    "focus": ((("home", "focus"), ("cutout", "cutout"), ("tools", "tools")), "tyst://play/brown"),
}

EN = dict(
    name="Tinnitus Sounds: Tyst", subtitle="Ringing ears relax with rain",
    keywords={"general": "white,noise,nature,music", "match": "notched,buzz,hissing",
              "sleep": "sleep,night", "focus": "focus,study,brown"},
    promo={"default": "Find the note closest to your ringing, then play rain, nature sounds and soft music with that note carved out.",
           "match": "A short guided match finds the note closest to your ringing and carves it out of every sound.",
           "sleep": "A black screen with dim warm text, a gentle fade-out and rain shaped to your note.",
           "focus": "A quiet bed of rain or noise under your other apps, with your note carved out."},
    captions={"home": "Calm sounds, shaped to your note", "cards": "A guided match, a few quiet minutes",
              "cutout": "Your note, carved out", "night": "A dim screen for late hours",
              "welcome": "Meet your note", "tools": "A 60-second quiet reset", "focus": "A quiet bed while you work"},
    description="""Tyst is a calm sound app for people who live with ringing in their ears.

Find your note
A guided match plays gentle sounds and helps you pick the one closest to your ringing. It takes a few quiet minutes. Tyst then carves that note out of everything you play, and you can see and hear the gap.

Listen your way
Rain, water, wind, wildlife, cozy rooms, travel, calm noise and soft music: more than 40 sounds and pieces. Night Screen dims everything, and widgets, Control Center and Siri start your sound.

Free
Sound Match, Hear the Cutout, the 60-second Quiet Reset, Custom Rain, and pink and brown noise.

Tyst Pro
One purchase, no subscription, shared with your family: every sound and piece, mixing, your own songs, separate ears, a second note and a one-page sheet for your audiologist.

Private
No account, no ads, no tracking. Your sound match stays on your iPhone.

Tyst is a wellness sound app, not medical care. See a doctor if your hearing drops suddenly, if the ringing is only on one side or beats like a pulse, or if you have dizziness or ear pain.""",
    iap={"pro": ("Tyst Pro", "All sounds, mixing and your own music"), "tip.small": ("Small tip", "A small thank you"),
         "tip.medium": ("Kind tip", "A kind thank you"), "tip.large": ("Generous tip", "A generous thank you")},
)

ES = dict(
    name="Acúfenos: Sonidos Tyst", subtitle="Calma para el pitido de oídos",
    keywords={"general": "tinnitus,lluvia,ruido,blanco", "match": "zumbido,siseo",
              "sleep": "dormir,noche,relajar", "focus": "concentración,estudio"},
    promo={"default": "Encuentra la nota más parecida a tu pitido y escucha lluvia, naturaleza y música suave con esa nota recortada.",
           "match": "Una breve búsqueda guiada encuentra la nota más parecida a tu pitido y la recorta de cada sonido.",
           "sleep": "Pantalla negra con texto tenue, apagado suave y lluvia moldeada según tu nota.",
           "focus": "Un fondo suave de lluvia o ruido bajo tus otras apps, con tu nota recortada."},
    captions={"home": "Sonidos calmos a tu medida", "cards": "Una búsqueda guiada y tranquila",
              "cutout": "Tu nota, recortada", "night": "Pantalla tenue para la noche",
              "welcome": "Conoce tu nota", "tools": "60 segundos de calma", "focus": "Un fondo suave para trabajar"},
    description="""Tyst es una app de sonidos tranquilos para quienes conviven con un pitido en los oídos.

Encuentra tu nota
Una búsqueda guiada reproduce sonidos suaves y te ayuda a elegir el más parecido a tu pitido. Lleva unos minutos de calma. Después Tyst recorta esa nota de todo lo que escuches, y puedes ver y oír el hueco.

Escucha a tu manera
Lluvia, agua, viento, fauna, rincones acogedores, viajes, ruidos calmos y música suave: más de 40 sonidos y piezas. La pantalla nocturna atenúa todo, y los widgets, el Centro de control y Siri inician tu sonido.

Gratis
Búsqueda de tu nota, Escucha el hueco, la pausa de calma de 60 segundos, Lluvia a tu medida y ruido rosa y marrón.

Tyst Pro
Un solo pago, sin suscripción, compartido con tu familia: todos los sonidos y piezas, mezclas, tus propias canciones, oídos por separado, una segunda nota y una hoja para tu audiólogo.

Privado
Sin cuenta, sin anuncios y sin rastreo. Tu nota se queda en tu iPhone.

Tyst es una app de sonidos de bienestar, no atención médica. Consulta a un médico si pierdes audición de repente, si el pitido es solo de un lado o late como el pulso, o si tienes mareos o dolor de oído.""",
    iap={"pro": ("Tyst Pro", "Todos los sonidos, mezclas y tu música"), "tip.small": ("Propina pequeña", "Un pequeño gracias"),
         "tip.medium": ("Propina amable", "Un amable gracias"), "tip.large": ("Propina generosa", "Un generoso gracias")},
)

FR = dict(
    name="Acouphènes : Sons Tyst", subtitle="Pluie douce, oreilles au calme",
    keywords={"general": "tinnitus,bruit,blanc,nature", "match": "sifflement,brun",
              "sleep": "sommeil,nuit,détente", "focus": "concentration,étude"},
    promo={"default": "Trouvez la note la plus proche de votre sifflement, puis écoutez pluie, nature et musique douce, cette note retirée.",
           "match": "Une courte recherche guidée trouve la note la plus proche de votre sifflement et la retire de chaque son.",
           "sleep": "Un écran noir au texte discret, un fondu doux et la pluie ajustée à votre note.",
           "focus": "Un fond de pluie ou de bruit doux sous vos autres apps, votre note retirée."},
    captions={"home": "Des sons calmes, sur votre note", "cards": "Une recherche guidée, au calme",
              "cutout": "Votre note, retirée", "night": "Un écran discret pour le soir",
              "welcome": "Découvrez votre note", "tools": "60 secondes de calme", "focus": "Un fond discret pour travailler"},
    description="""Tyst est une app de sons apaisants pour celles et ceux qui vivent avec des sifflements d’oreilles.

Trouvez votre note
Une recherche guidée joue des sons doux et vous aide à choisir le plus proche de votre sifflement. Comptez quelques minutes au calme. Tyst retire ensuite cette note de tout ce que vous écoutez, et vous pouvez voir et entendre le creux.

Écoutez à votre façon
Pluie, eau, vent, faune, ambiances douillettes, voyage, bruits doux et musique calme : plus de 40 sons et morceaux. L’écran de nuit assombrit tout, et les widgets, le Centre de contrôle et Siri lancent votre son.

Gratuit
La recherche de votre note, Écouter le creux, la pause calme de 60 secondes, Pluie sur mesure et les bruits rose et brun.

Tyst Pro
Un seul achat, sans abonnement, partagé avec votre famille : tous les sons et morceaux, les mélanges, vos propres titres, les oreilles séparées, une deuxième note et une fiche pour votre audioprothésiste.

Privé
Ni compte, ni publicité, ni suivi. Votre note reste sur votre iPhone.

Tyst est une app de sons bien-être, pas un soin médical. Consultez un médecin si votre audition baisse soudainement, si le sifflement n’est que d’un côté ou bat comme un pouls, ou si vous avez des vertiges ou mal à l’oreille.""",
    iap={"pro": ("Tyst Pro", "Tous les sons, mélanges et votre musique"), "tip.small": ("Petit pourboire", "Un petit merci"),
         "tip.medium": ("Gentil pourboire", "Un gentil merci"), "tip.large": ("Pourboire généreux", "Un grand merci")},
)

DE = dict(
    name="Tinnitus Klänge: Tyst", subtitle="Regen & Rauschen bei Ohrton",
    keywords={"general": "ohrgeräusche,weißes,natur,musik", "match": "pfeifen,summen",
              "sleep": "einschlafen,nacht,ruhe", "focus": "konzentration,lernen"},
    promo={"default": "Finden Sie den Ton, der Ihrem Pfeifen am nächsten ist, und hören Sie Regen, Natur und leise Musik ohne ihn.",
           "match": "Eine kurze geführte Suche findet den Ton, der Ihrem Pfeifen am nächsten ist, und spart ihn aus.",
           "sleep": "Schwarzer Bildschirm mit gedimmtem Text, sanftes Ausblenden und Regen nach Ihrem Ton.",
           "focus": "Ein leiser Teppich aus Regen oder Rauschen unter anderen Apps, ohne Ihren Ton."},
    captions={"home": "Ruhige Klänge für Ihren Ton", "cards": "Geführte Suche in aller Ruhe",
              "cutout": "Ihr Ton, ausgespart", "night": "Gedimmt für späte Stunden",
              "welcome": "Lernen Sie Ihren Ton kennen", "tools": "60 Sekunden Ruhepause", "focus": "Leiser Teppich beim Arbeiten"},
    description="""Tyst ist eine ruhige Klang-App für Menschen, die mit Ohrgeräuschen leben.

Finden Sie Ihren Ton
Eine geführte Suche spielt sanfte Klänge und hilft Ihnen, den zu wählen, der Ihrem Pfeifen am nächsten ist. Das dauert ein paar ruhige Minuten. Danach spart Tyst diesen Ton aus allem aus, was Sie hören, und Sie können die Lücke sehen und hören.

Hören, wie Sie mögen
Regen, Wasser, Wind, Tierwelt, Gemütliches, Reisen, ruhiges Rauschen und leise Musik: über 40 Klänge und Stücke. Die Nachtansicht dunkelt alles ab, und Widgets, Kontrollzentrum und Siri starten Ihren Klang.

Kostenlos
Tonsuche, Die Lücke hören, die 60-Sekunden-Ruhepause, Ihr Regen sowie rosa und braunes Rauschen.

Tyst Pro
Ein Kauf, kein Abo, mit der Familie teilbar: alle Klänge und Stücke, Mischen, eigene Titel, Ohren getrennt, ein zweiter Ton und ein Datenblatt für Ihre Hörakustik.

Privat
Kein Konto, keine Werbung, kein Tracking. Ihr Ton bleibt auf Ihrem iPhone.

Tyst ist eine Wellness-Klang-App und keine medizinische Versorgung. Gehen Sie zum Arzt, wenn Ihr Gehör plötzlich nachlässt, das Pfeifen nur auf einer Seite ist oder pulsiert, oder bei Schwindel oder Ohrenschmerzen.""",
    iap={"pro": ("Tyst Pro", "Alle Klänge, Mischen und eigene Musik"), "tip.small": ("Kleines Trinkgeld", "Ein kleines Dankeschön"),
         "tip.medium": ("Nettes Trinkgeld", "Ein herzliches Dankeschön"), "tip.large": ("Großes Trinkgeld", "Ein großes Dankeschön")},
)

IT = dict(
    name="Acufene: Suoni Tyst", subtitle="Pioggia e calma per i fischi",
    keywords={"general": "tinnitus,rumore,bianco,natura", "match": "ronzio,orecchie",
              "sleep": "sonno,dormire,notte", "focus": "concentrazione,studio"},
    promo={"default": "Trova la nota più vicina al tuo fischio, poi ascolta pioggia, natura e musica leggera senza quella nota.",
           "match": "Una breve ricerca guidata trova la nota più vicina al tuo fischio e la ritaglia da ogni suono.",
           "sleep": "Schermo nero con testo tenue, dissolvenza dolce e pioggia modellata sulla tua nota.",
           "focus": "Un sottofondo di pioggia o rumore sotto le altre app, senza la tua nota."},
    captions={"home": "Suoni calmi sulla tua nota", "cards": "Una ricerca guidata, con calma",
              "cutout": "La tua nota, ritagliata", "night": "Schermo tenue per la sera",
              "welcome": "Scopri la tua nota", "tools": "60 secondi di quiete", "focus": "Un sottofondo per lavorare"},
    description="""Tyst è un’app di suoni tranquilli per chi convive con i fischi alle orecchie.

Trova la tua nota
Una ricerca guidata riproduce suoni leggeri e ti aiuta a scegliere il più vicino al tuo fischio. Bastano pochi minuti di calma. Poi Tyst ritaglia quella nota da tutto ciò che ascolti, e puoi vedere e sentire l’incavo.

Ascolta a modo tuo
Pioggia, acqua, vento, fauna, atmosfere accoglienti, viaggi, rumori calmi e musica leggera: oltre 40 tra suoni e brani. Lo schermo notte abbassa tutto, e widget, Centro di Controllo e Siri avviano il tuo suono.

Gratis
Ricerca della nota, Ascolta l’incavo, la pausa di quiete di 60 secondi, Pioggia su misura e rumore rosa e marrone.

Tyst Pro
Un solo acquisto, senza abbonamento, condiviso in famiglia: tutti i suoni e i brani, i mix, la tua musica, orecchie separate, una seconda nota e un foglio per il tuo audiologo.

Privato
Nessun account, pubblicità o tracciamento. La tua nota resta sul tuo iPhone.

Tyst è un’app di suoni per il benessere, non assistenza medica. Consulta un medico se l’udito cala all’improvviso, se il fischio è solo da un lato o pulsa, oppure se hai capogiri o mal d’orecchio.""",
    iap={"pro": ("Tyst Pro", "Tutti i suoni, mix e la tua musica"), "tip.small": ("Piccola mancia", "Un piccolo grazie"),
         "tip.medium": ("Mancia gentile", "Un grazie di cuore"), "tip.large": ("Mancia generosa", "Un grande grazie")},
)

NL = dict(
    name="Tinnitus Geluiden: Tyst", subtitle="Rust bij piepende oren",
    keywords={"general": "oorsuizen,ruis,regen,natuur", "match": "fluittoon,brom",
              "sleep": "slapen,nacht", "focus": "concentratie,studeren"},
    promo={"default": "Vind de toon die het dichtst bij je piep ligt en luister naar regen, natuur en zachte muziek zonder die toon.",
           "match": "Een korte begeleide zoektocht vindt de toon die het dichtst bij je piep ligt en laat die weg.",
           "sleep": "Zwart scherm met gedimde tekst, zacht uitfaden en regen op jouw toon afgestemd.",
           "focus": "Een zachte laag regen of ruis onder je andere apps, zonder jouw toon."},
    captions={"home": "Rustige geluiden op jouw toon", "cards": "Rustig en begeleid zoeken",
              "cutout": "Jouw toon, weggelaten", "night": "Gedimd voor de late uren",
              "welcome": "Ontmoet jouw toon", "tools": "60 seconden rust", "focus": "Zachte achtergrond bij het werk"},
    description="""Tyst is een rustige geluidsapp voor mensen die leven met piepende oren.

Vind jouw toon
Een begeleide zoektocht speelt zachte geluiden af en helpt je het geluid te kiezen dat het dichtst bij je piep ligt. Het kost een paar rustige minuten. Daarna laat Tyst die toon weg uit alles wat je afspeelt, en je kunt het gat zien en horen.

Luister op jouw manier
Regen, water, wind, dieren, knusse kamers, onderweg, rustige ruis en zachte muziek: meer dan 40 geluiden en stukken. Het nachtscherm dimt alles, en widgets, het bedieningspaneel en Siri starten je geluid.

Gratis
Toon zoeken, Hoor de uitsparing, 60 seconden rust, Jouw regen en roze en bruine ruis.

Tyst Pro
Eén aankoop, geen abonnement, te delen met je gezin: alle geluiden en stukken, mixen, je eigen nummers, oren apart, een tweede toon en een overzicht voor je audicien.

Privé
Geen account, geen reclame, geen tracking. Jouw toon blijft op je iPhone.

Tyst is een wellness-geluidsapp, geen medische zorg. Ga naar de dokter als je gehoor plotseling minder wordt, de piep maar aan één kant zit of klopt als een hartslag, of bij duizeligheid of oorpijn.""",
    iap={"pro": ("Tyst Pro", "Alle geluiden, mixen en je eigen muziek"), "tip.small": ("Kleine fooi", "Een klein bedankje"),
         "tip.medium": ("Lieve fooi", "Een hartelijk bedankje"), "tip.large": ("Royale fooi", "Een groot bedankje")},
)

SV = dict(
    name="Tinnitus Ljud: Tyst", subtitle="Lugn för ringande öron",
    keywords={"general": "öronsus,brus,regn,natur,musik", "match": "pip,susande",
              "sleep": "sömn,natt", "focus": "fokus,studier"},
    promo={"default": "Hitta tonen som ligger närmast ditt pip och lyssna på regn, natur och mjuk musik utan den.",
           "match": "En kort guidad sökning hittar tonen närmast ditt pip och skär bort den ur varje ljud.",
           "sleep": "Svart skärm med dämpad text, mjuk uttoning och regn inställt efter din ton.",
           "focus": "En lugn matta av regn eller brus under dina andra appar, utan din ton."},
    captions={"home": "Lugna ljud efter din ton", "cards": "En guidad sökning i lugn och ro",
              "cutout": "Din ton, bortskuren", "night": "Dämpad skärm för sena timmar",
              "welcome": "Möt din ton", "tools": "60 sekunders lugnpaus", "focus": "En lugn ljudmatta på jobbet"},
    description="""Tyst är en lugn ljudapp för dig som lever med pip i öronen.

Hitta din ton
En guidad sökning spelar mjuka ljud och hjälper dig att välja det som ligger närmast ditt pip. Det tar några lugna minuter. Sedan skär Tyst bort den tonen ur allt du spelar, och du kan se och höra glappet.

Lyssna på ditt sätt
Regn, vatten, vind, djurliv, mysiga rum, resor, lugnt brus och mjuk musik: över 40 ljud och stycken. Nattskärmen dämpar allt, och widgetar, Kontrollcenter och Siri startar ditt ljud.

Gratis
Tonsökningen, Hör urtaget, 60 sekunders lugnpaus, Ditt regn samt rosa och brunt brus.

Tyst Pro
Ett köp, ingen prenumeration, delas med familjen: alla ljud och stycken, mixar, egna låtar, öronen var för sig, en andra ton och ett blad till din audionom.

Privat
Inget konto, inga annonser, ingen spårning. Din ton stannar på din iPhone.

Tyst är en ljudapp för välbefinnande, inte sjukvård. Kontakta läkare om hörseln plötsligt försämras, om pipet bara hörs på ena sidan eller pulserar, eller om du har yrsel eller ont i örat.""",
    iap={"pro": ("Tyst Pro", "Alla ljud, mixar och din egen musik"), "tip.small": ("Liten dricks", "Ett litet tack"),
         "tip.medium": ("Snäll dricks", "Ett varmt tack"), "tip.large": ("Generös dricks", "Ett stort tack")},
)

PT_BR = dict(
    name="Zumbido no Ouvido: Tyst", subtitle="Sons calmos de chuva e ruído",
    keywords={"general": "tinnitus,branco,natureza", "match": "apito,acufeno",
              "sleep": "dormir,noite,relaxar", "focus": "foco,estudo,música"},
    promo={"default": "Encontre a nota mais parecida com o seu zumbido e ouça chuva, natureza e música suave sem ela.",
           "match": "Uma busca guiada rápida encontra a nota mais parecida com o seu zumbido e a recorta dos sons.",
           "sleep": "Tela preta com texto suave, desvanecimento gentil e chuva ajustada à sua nota.",
           "focus": "Um fundo suave de chuva ou ruído junto com outros apps, sem a sua nota."},
    captions={"home": "Sons calmos na sua medida", "cards": "Uma busca guiada e tranquila",
              "cutout": "Sua nota, recortada", "night": "Tela discreta para a noite",
              "welcome": "Conheça a sua nota", "tools": "60 segundos de calma", "focus": "Um fundo suave para trabalhar"},
    description="""Tyst é um app de sons calmos para quem convive com zumbido no ouvido.

Encontre a sua nota
Uma busca guiada toca sons suaves e ajuda você a escolher o mais parecido com o seu zumbido. Leva alguns minutos de calma. Depois o Tyst recorta essa nota de tudo o que você ouvir, e dá para ver e ouvir o vão.

Ouça do seu jeito
Chuva, água, vento, animais, ambientes aconchegantes, viagem, ruídos calmos e música suave: mais de 40 sons e músicas. A tela noturna escurece tudo, e widgets, Central de Controle e Siri iniciam o seu som.

Grátis
Busca da sua nota, Ouça o recorte, a pausa tranquila de 60 segundos, Chuva sob medida e ruídos rosa e marrom.

Tyst Pro
Uma compra única, sem assinatura, compartilhada com a família: todos os sons e músicas, misturas, suas próprias músicas, ouvidos separados, uma segunda nota e uma folha para o seu audiologista.

Privado
Sem conta, sem anúncios e sem rastreamento. Sua nota fica no seu iPhone.

Tyst é um app de sons para o bem-estar, não é assistência médica. Procure um médico se a audição cair de repente, se o zumbido for só de um lado ou pulsar, ou se sentir tontura ou dor de ouvido.""",
    iap={"pro": ("Tyst Pro", "Todos os sons, misturas e sua música"), "tip.small": ("Gorjeta pequena", "Um pequeno obrigado"),
         "tip.medium": ("Gorjeta gentil", "Um obrigado gentil"), "tip.large": ("Gorjeta generosa", "Um grande obrigado")},
)

JA = dict(
    name="耳鳴りサウンド: Tyst", subtitle="雨と自然音で耳を休める",
    keywords={"general": "耳鳴,雨音,波音,環境音", "match": "キーン,耳の音",
              "sleep": "睡眠,安眠", "focus": "集中,勉強"},
    promo={"default": "耳鳴りに近い音を見つけ、その音だけを取り除いた雨音や自然の音、やさしい音楽を流せます。",
           "match": "短いガイドに沿って耳鳴りに近い音を探し、すべてのサウンドからその音を取り除きます。",
           "sleep": "黒い画面と控えめな文字、ゆるやかなフェードアウト、あなたの音に合わせた雨音。",
           "focus": "ほかのアプリと一緒に、あなたの音を除いた雨音やノイズを静かに流せます。"},
    captions={"home": "あなたの音に合わせた静かな音", "cards": "ガイドに沿って、ゆっくり探す",
              "cutout": "あなたの音だけ、そっと除去", "night": "夜ふけにやさしい画面",
              "welcome": "あなたの音を見つける", "tools": "60秒の静けさ", "focus": "作業中の静かなBGMに"},
    description="""Tystは、耳鳴りと暮らす人のための、静かなサウンドアプリです。

あなたの音を見つける
ガイドに沿ってやわらかな音を聞き比べ、耳鳴りにいちばん近い音を選びます。静かに数分ほど。その後は再生するすべての音からその音が取り除かれ、すき間を目と耳で確かめられます。

好きな聞き方で
雨、水、風、生き物、くつろぎ、旅、ノイズ、静かな音楽。40種類以上の音と曲を用意しています。ナイト画面は表示を暗くし、ウィジェット、コントロールセンター、Siriから再生できます。

無料で使える機能
音合わせ、くぼみを聞く、60秒の静けさリセット、あなたの雨、ピンクノイズとブラウンノイズ。

Tyst Pro
一度の購入でずっと使え、サブスクリプションはありません。ファミリー共有に対応し、すべての音と曲、ミックス、自分の曲、左右別々の調整、2つ目の音、聴覚の専門家に渡せる1ページの資料が使えます。

プライバシー
アカウント、広告、追跡はありません。音合わせの結果はiPhoneの中にだけ保存されます。

Tystはリラックス用のサウンドアプリで、医療ではありません。急に聞こえが悪くなった、耳鳴りが片側だけ、または脈打つように聞こえる、めまいや耳の痛みがある場合は、医師の診察を受けてください。""",
    iap={"pro": ("Tyst Pro", "全サウンド、ミックス、自分の音楽"), "tip.small": ("小さなチップ", "ささやかなお礼"),
         "tip.medium": ("やさしいチップ", "心からのお礼"), "tip.large": ("大きなチップ", "大きな感謝")},
)

KO = dict(
    name="이명 사운드: Tyst", subtitle="빗소리로 쉬어가는 귀",
    keywords={"general": "백색소음,자연음", "match": "귀울림,삐소리",
              "sleep": "수면,휴식", "focus": "집중,공부"},
    promo={"default": "내 이명과 가장 비슷한 음을 찾고, 그 음을 덜어낸 빗소리와 자연의 소리, 잔잔한 음악을 들어보세요.",
           "match": "짧은 안내를 따라 이명과 가장 비슷한 음을 찾아 모든 소리에서 덜어냅니다.",
           "sleep": "은은한 글씨의 검은 화면, 부드러운 끄기, 내 음에 맞춘 빗소리.",
           "focus": "다른 앱과 함께, 내 음을 덜어낸 빗소리나 노이즈를 잔잔하게 틀어두세요."},
    captions={"home": "내 음에 맞춘 잔잔한 소리", "cards": "안내를 따라 천천히 찾기",
              "cutout": "내 음만 부드럽게 덜어내기", "night": "늦은 밤을 위한 은은한 화면",
              "welcome": "내 음을 만나보세요", "tools": "60초 고요 휴식", "focus": "일할 때 잔잔한 배경음"},
    description="""Tyst는 이명과 함께 지내는 분들을 위한 잔잔한 사운드 앱입니다.

내 음 찾기
안내에 따라 부드러운 소리를 듣고 이명과 가장 가까운 소리를 고르세요. 조용히 몇 분이면 됩니다. 이후 재생하는 모든 소리에서 그 음이 빠지며, 빈 곳을 눈과 귀로 확인할 수 있어요.

원하는 대로 듣기
비, 물, 바람, 동물, 아늑한 공간, 여행, 노이즈, 잔잔한 음악까지 40가지가 넘는 소리와 곡이 있습니다. 야간 화면은 화면을 어둡게 하고, 위젯과 제어 센터, Siri로 재생을 시작할 수 있어요.

무료 기능
음 찾기, 빈 음 들어보기, 60초 고요 휴식, 맞춤 빗소리, 핑크 노이즈와 브라운 노이즈.

Tyst Pro
한 번 구매로 계속 사용하며 구독이 없습니다. 가족 공유가 가능하고, 모든 소리와 곡, 믹스, 내 음악, 좌우 따로, 두 번째 음, 청각 전문가용 한 장 요약을 제공합니다.

개인정보
계정, 광고, 추적이 없습니다. 내 음 정보는 iPhone에만 남습니다.

Tyst는 웰니스 사운드 앱이며 의료 서비스가 아닙니다. 갑자기 청력이 떨어지거나, 이명이 한쪽에서만 들리거나 맥박처럼 뛰거나, 어지럼증이나 귀 통증이 있으면 의사를 찾으세요.""",
    iap={"pro": ("Tyst Pro", "모든 소리, 믹스, 내 음악"), "tip.small": ("작은 팁", "작은 감사 인사"),
         "tip.medium": ("다정한 팁", "따뜻한 감사 인사"), "tip.large": ("넉넉한 팁", "큰 감사 인사")},
)


def variant(base, swaps=(), **changes):
    """A regional copy: whole-field changes, then word swaps through the text."""
    def swap(value):
        if isinstance(value, str):
            for old, new in swaps:
                value = value.replace(old, new)
            return value
        if isinstance(value, dict):
            return {k: swap(v) for k, v in value.items()}
        if isinstance(value, tuple):
            return tuple(swap(v) for v in value)
        return value
    out = {k: swap(v) for k, v in base.items()}
    out.update(changes)
    return out


BRITISH = (("cozy rooms", "cosy rooms"), ("Control Center", "Control Centre"))

# App Store Connect locale -> (copy, app language, Apple locale)
LOCALES = {
    "en-US": (EN, "en", "en_US"),
    "en-GB": (variant(EN, BRITISH, name="Tinnitus Calm Sounds: Tyst", subtitle="Notched rain for ringing ears",
                      keywords={"general": "noise,white,ocean,green", "match": "buzzing,hiss,whistling",
              "sleep": "sleep,soothing", "focus": "focus,study,brown"}), "en-GB", "en_GB"),
    "en-CA": (variant(EN, (("cozy rooms", "cozy rooms"),), subtitle="Calm audio for ringing ears",
                      keywords={"general": "rain,white,noise,nature", "match": "notched,buzz,hiss",
              "sleep": "sleep,night,fan", "focus": "focus,study,brown"}), "en-CA", "en_CA"),
    "en-AU": (variant(EN, BRITISH, subtitle="Rain and noise for ear ringing",
                      keywords={"general": "white,pink,ocean,nature", "match": "notch,buzz,hiss",
              "sleep": "sleep,calm,quiet", "focus": "focus,study,brown"}), "en-AU", "en_AU"),
    "es-ES": (ES, "es", "es_ES"),
    "es-MX": (variant(ES, (("audiólogo", "audiólogo"),), subtitle="Lluvia para oídos que zumban",
                      keywords={"general": "tinnitus,ruido,blanco,música", "match": "pitido,siseo",
              "sleep": "dormir,noche,calma", "focus": "concentración,marrón"}), "es-419", "es_MX"),
    "fr-FR": (FR, "fr", "fr_FR"),
    "fr-CA": (variant(FR, (("audioprothésiste", "audiologiste"),), subtitle="Calme pour oreilles sifflantes",
                      keywords={"general": "tinnitus,bruit,blanc,pluie", "match": "bourdonnement",
              "sleep": "dormir,soir,détente", "focus": "concentration,brun"}), "fr-CA", "fr_CA"),
    "de-DE": (DE, "de", "de_DE"),
    "it": (IT, "it", "it_IT"),
    "nl-NL": (NL, "nl", "nl_NL"),
    "sv": (SV, "sv", "sv_SE"),
    "pt-BR": (PT_BR, "pt-BR", "pt_BR"),
    "pt-PT": (variant(PT_BR, (
        ("um app de sons", "uma app de sons"), ("você a escolher", "a escolher"), ("tudo o que você ouvir", "tudo o que ouvir"),
        ("Ouça do seu jeito", "Ouça à sua maneira"), ("Central de Controle", "Central de controlo"), ("junto com outros apps", "com outras apps"),
        ("A tela noturna", "O ecrã noturno"), ("Tela preta", "Ecrã preto"), ("Tela discreta", "Ecrã discreto"),
        ("rastreamento", "rastreio"), ("compartilhada", "partilhada"), ("desvanecimento gentil", "desvanecimento suave"),
        ("marrom", "castanho"), ("Ouça o recorte", "Ouça o recorte"), ("Chuva sob medida", "Chuva à medida"),
        ("se a audição cair", "se a audição baixar"), ("Procure um médico", "Consulte um médico"), ("tontura", "tonturas")),
        name="Acufenos: Sons Tyst", subtitle="Chuva calma para zumbidos",
        keywords={"general": "tinnitus,branco,natureza", "match": "ouvido,apito",
              "sleep": "dormir,noite,relaxar", "focus": "foco,estudo,música"}), "pt-PT", "pt_PT"),
    "ja": (JA, "ja", "ja_JP"),
    "ko": (KO, "ko", "ko_KR"),
}
