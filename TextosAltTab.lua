-- Goblin Nanny: textos do modo Alt+Tab, da escolha de modo e das sugestões ao entrar.
-- Junta no idioma do cliente o que já existe em ns.L e ns.FALAS. As piadas são adaptadas, não traduzidas.
local ADDON, ns = ...

-- Ordem dos textos de interface em cada idioma
local CHAVES = {
  "MODE_FOCUS", "MODE_SET", "AT_INTRO", "AT_WHEN", "AT_HOW", "AT_FLASH", "AT_STAY", "AT_IDLE", "AT_QUESTS",
  "C_VOO", "C_FABRICA", "C_VIDA", "C_GRUPO", "C_CONVITE", "C_SUSSURRO", "C_APANHA", "C_CAINDO",
  "AT_WHILE", "S_VOO", "S_FABRICA", "S_VIDA", "S_GRUPO", "S_CONVITE", "S_SUSSURRO", "S_APANHA", "S_CAINDO",
  "CH_TITLE", "CH_SUB", "CH_F_SUB", "CH_F_LIST", "CH_A_SUB", "CH_A_LIST", "CH_FOOT",
  "SND_ON", "SUG_TITLE", "SUG_MORE", "SUG_ON", "SUG_ONE", "SUG_MANY", "SUG_MANYX", "SUG_FIN", "SUG_PROF", "SUG_TRAIN", "SUG_REST", "MANY", "NEW_VERSION", "SUG_ZONE",
}

local UI, F = {}, {}

UI.ptBR = {
  "Foco", "Modo: %s", "Vai fazer outra coisa. Eu fico de olho no jogo e te chamo.", "Me chama quando", "Como chamar", "Piscar o ícone do WoW", "Ficar até eu me mexer", "Só se eu parar por", "Quests prontas",
  "Voo chegou", "Terminou de fabricar", "Vida e mana cheias", "Grupo, fila ou ready check", "Convite, summon ou troca", "Sussurro", "Apanhando parado", "Quase caindo",
  "Enquanto você passeava:", "O voo chegou", "A fabricação terminou", "Você já descansou", "Te chamaram pro grupo", "Tem um convite na tela", "%s te mandou um sussurro", "Tem bicho te batendo", "O jogo vai te desconectar",
  "Como você quer que eu trabalhe?", "Escolhe logo. Dá pra trocar depois nas configurações.", "Eu fico em cima de você.", "Pergunto o que veio fazer\nDou bronca se enrolar\nGrito se parar no pull\nLembro da pausa", "Vai fazer outra coisa, eu te chamo.", "Voo chegou\nAcabou de fabricar\nTe chamaram\nTem bicho te batendo", "Consertar, bolsa cheia e quests prontas: eu aviso nos dois.",
  "Sons ligados", "Sem ideia? Clica numa", "Outras", "Sugestões ao entrar", "Entregar %s", "Entregar %d quests em %s", "Entregar %d quests", "Terminar %s", "Subir %s até %d", "Falar com o trainer de %s", "Upar com XP descansado", "Olha quanta coisa acumulada:", "Saiu versão nova: %s (a sua é a %s). Atualize no CurseForge.", "Fazer quests em %s",
}
F.ptBR = {
  VOO      = { "Chegou! Desce do bicho que ele tem mais o que fazer.", "O voo acabou faz tempo. Vai morar aí em cima?", "Pousou! Paguei passagem só de ida, anda." },
  FABRICA  = { "Acabou o serviço. Bota mais ou guarda isso.", "Tá tudo pronto e você sumiu. Quem vai recolher, eu?", "Terminou! Ferramenta parada não enche bolso." },
  VIDA     = { "Já descansou demais. Levanta!", "Tá cheio de vida e continua sentado. Que desperdício.", "Acabou o lanche! Volta pro trabalho." },
  GRUPO    = { "Te chamaram! Corre, que ninguém espera por você.", "Tanto tempo na fila e some na hora boa? Aceita logo!", "O grupo tá pronto. Só falta você, como sempre." },
  CONVITE  = { "Tem gente te chamando. Eu não sou sua secretária.", "Olha a tela! Tão esperando sua resposta.", "Clica logo nisso antes que desistam de você." },
  SUSSURRO = { "Falaram com você. Responde, mal-educado.", "{q} te mandou mensagem. Eu não li. Li sim.", "Tem recado de {q}. Deixar no vácuo é feio." },
  APANHA   = { "Tem bicho te batendo, e você aí no celular. Volta!", "Tão te batendo! Eu não vou pagar esse conserto.", "Larga isso e luta! Fantasma não faz quest." },
  CAINDO   = { "O jogo vai te expulsar! Mexe esse dedo!", "Mais um pouco e te botam pra fora. Anda!", "Vai cair! Dá um pulo aí, só pra eu ver." },
  SUGERE   = { "Sem ideia, né? Já olhei suas coisas. Escolhe uma.", "Fucei seu diário e achei serviço. Escolhe aí.", "Eu já fiz a lista por você, preguiçoso. É só clicar." },
}

UI.enUS = {
  "Focus", "Mode: %s", "Go do something else. I'll watch the game and call you.", "Call me when", "How to call me", "Flash the WoW icon", "Stay until I move", "Only if I'm idle for", "Finished quests",
  "Flight landed", "Crafting finished", "Health and mana full", "Group, queue, ready check", "Invite, summon or trade", "Whisper", "Getting hit while idle", "About to be kicked",
  "While you were wandering:", "Your flight landed", "Your crafting is done", "You're fully rested", "Your group is calling", "There's a request on screen", "%s whispered you", "Something is hitting you", "You're about to disconnect",
  "How do you want me to work?", "Hurry up and pick. You can change it later in the settings.", "I'm on your back.", "I ask what you came to do\nI scold you for stalling\nI yell if you freeze in a pull\nI remind you to take breaks", "Go do your thing, I'll call you.", "Flight landed\nCrafting finished\nSomeone wants you\nSomething is hitting you", "Repairs, full bags and finished quests: I do those in both.",
  "Sounds on", "No idea? Click one", "Others", "Suggestions on login", "Turn in %s", "Turn in %d quests in %s", "Turn in %d quests", "Finish %s", "Raise %s to %d", "See the %s trainer", "Level with rested XP", "Look at all this piled up:", "A new version is out: %s (you have %s). Update it on CurseForge.", "Do quests in %s",
}
F.enUS = {
  VOO      = { "We're here! Get off the poor beast, it has a life.", "You landed ages ago. Planning to live up there?", "Landed! I paid for one way, so move it." },
  FABRICA  = { "Job's done. Queue more or put it away.", "Everything's ready and you vanished. Who's picking it up, me?", "Finished! Idle tools don't fill pockets." },
  VIDA     = { "You've rested plenty. Up!", "Full of life and still sitting. What a waste.", "Snack time's over! Back to work." },
  GRUPO    = { "They called you! Run, nobody waits for you.", "All that time in line and you vanish now? Accept it!", "The group is ready. Just missing you, as usual." },
  CONVITE  = { "Somebody wants you. I'm not your secretary.", "Look at the screen! They're waiting for an answer.", "Click it before they change their mind about you." },
  SUSSURRO = { "Someone talked to you. Answer, where are your manners?", "{q} sent you a message. I didn't read it. Yes I did.", "Message from {q}. Ignoring people is ugly." },
  APANHA   = { "Something's hitting you while you stare at your phone. Get back!", "You're getting beaten up! I'm not paying for those repairs.", "Drop that and fight! Ghosts don't do quests." },
  CAINDO   = { "The game's about to throw you out! Move a finger!", "A little longer and they'll show you the door. Move!", "You're about to drop! Give me a jump, just so I can see it." },
  SUGERE   = { "No ideas, huh? I went through your things. Pick one.", "I snooped in your journal and found work. Pick.", "I made the list for you, lazybones. Just click." },
}

UI.deDE = {
  "Fokus", "Modus: %s", "Mach ruhig was anderes. Ich behalte das Spiel im Auge und rufe dich.", "Ruf mich, wenn", "Wie rufen", "WoW-Symbol blinken lassen", "Bleiben, bis ich mich bewege", "Nur wenn untätig seit", "Fertige Quests",
  "Flug gelandet", "Herstellung fertig", "Leben und Mana voll", "Gruppe, Warteschlange", "Einladung, Handel", "Flüstern", "Untätig unter Beschuss", "Kurz vorm Rauswurf",
  "Während du weg warst:", "Dein Flug ist gelandet", "Die Herstellung ist fertig", "Du bist ausgeruht", "Deine Gruppe ruft", "Eine Anfrage wartet", "%s hat dir geflüstert", "Etwas schlägt auf dich ein", "Du fliegst gleich raus",
  "Wie soll ich arbeiten?", "Entscheid dich endlich. Ändern geht später in den Einstellungen.", "Ich sitze dir im Nacken.", "Ich frage, was du vorhast\nIch schimpfe beim Trödeln\nIch brülle, wenn du erstarrst\nIch erinnere an Pausen", "Mach dein Ding, ich rufe dich.", "Flug gelandet\nHerstellung fertig\nJemand will was von dir\nEtwas schlägt auf dich ein", "Reparieren, volle Taschen, fertige Quests: mache ich in beiden.",
  "Töne an", "Keine Idee? Klick eins an", "Andere", "Vorschläge beim Einloggen", "%s abgeben", "%d Quests abgeben in %s", "%d Quests abgeben", "%s abschließen", "%s auf %d bringen", "Lehrer aufsuchen: %s", "Mit Erholungsbonus leveln", "Schau, was sich alles angesammelt hat:", "Neue Version verfügbar: %s (du hast %s). Aktualisiere sie auf CurseForge.", "Quests machen in %s",
}
F.deDE = {
  VOO      = { "Angekommen! Runter von dem Vieh, das hat auch noch was vor.", "Du bist längst gelandet. Willst du da oben einziehen?", "Gelandet! Ich hab nur die Hinfahrt bezahlt, also los." },
  FABRICA  = { "Arbeit erledigt. Leg nach oder räum es weg.", "Alles fertig und du bist verschwunden. Wer räumt das weg, ich?", "Fertig! Faules Werkzeug füllt keinen Beutel." },
  VIDA     = { "Genug gefaulenzt. Hoch mit dir!", "Kerngesund und sitzt immer noch. Was für eine Verschwendung.", "Brotzeit ist vorbei! Zurück an die Arbeit." },
  GRUPO    = { "Du wirst gerufen! Lauf, auf dich wartet keiner.", "So lange angestanden und jetzt weg? Nimm schon an!", "Die Gruppe ist bereit. Nur du fehlst, wie immer." },
  CONVITE  = { "Da will jemand was von dir. Ich bin nicht deine Sekretärin.", "Schau auf den Bildschirm! Die warten auf eine Antwort.", "Klick das an, bevor sie es sich anders überlegen." },
  SUSSURRO = { "Jemand redet mit dir. Antworte, du Flegel!", "{q} hat dir geschrieben. Ich hab's nicht gelesen. Doch, hab ich.", "Nachricht von {q}. Leute ignorieren gehört sich nicht." },
  APANHA   = { "Da haut dich was, und du glotzt aufs Handy. Zurück!", "Du kriegst Prügel! Die Reparatur zahl ich nicht.", "Leg das weg und kämpfe! Geister machen keine Quests." },
  CAINDO   = { "Das Spiel wirft dich gleich raus! Beweg einen Finger!", "Noch ein bisschen, und du stehst vor der Tür. Los!", "Gleich bist du weg! Hüpf mal, damit ich's sehe." },
  SUGERE   = { "Keine Idee, was? Ich hab deine Sachen durchgesehen. Such dir was aus.", "Ich hab in deinem Tagebuch geschnüffelt und Arbeit gefunden. Wähl!", "Ich hab dir die Liste schon gemacht, Faulpelz. Nur noch klicken." },
}

UI.frFR = {
  "Concentration", "Mode : %s", "Va faire autre chose. Je surveille le jeu et je t'appelle.", "Appelle-moi quand", "Comment m'appeler", "Faire clignoter l'icône WoW", "Rester jusqu'à ce que je bouge", "Seulement si inactif depuis", "Quêtes finies",
  "Vol arrivé", "Fabrication finie", "Vie et mana pleines", "Groupe, file, appel", "Invitation, échange", "Chuchotement", "Frappé sans réagir", "Bientôt déconnecté",
  "Pendant ta balade :", "Ton vol est arrivé", "La fabrication est finie", "Tu es bien reposé", "Ton groupe t'appelle", "Une demande t'attend", "%s t'a chuchoté", "On te tape dessus", "Tu vas être déconnecté",
  "Comment veux-tu que je travaille ?", "Allez, choisis. Tu pourras changer dans les réglages.", "Je suis sur ton dos.", "Je demande ton programme\nJe gronde si tu traînes\nJe crie si tu te figes\nJe rappelle les pauses", "Fais ta vie, je t'appelle.", "Vol arrivé\nFabrication finie\nOn te demande\nOn te tape dessus", "Réparations, sacs pleins, quêtes finies : je préviens dans les deux.",
  "Sons activés", "Pas d'idée ? Clique", "Autres", "Suggestions à la connexion", "Rendre %s", "Rendre %d quêtes à %s", "Rendre %d quêtes", "Finir %s", "Monter %s à %d", "Voir le maître : %s", "Monter avec l'XP de repos", "Regarde tout ce qui s'est accumulé :", "Une nouvelle version est sortie : %s (tu as la %s). Mets à jour sur CurseForge.", "Faire des quêtes à %s",
}
F.frFR = {
  VOO      = { "On est arrivés ! Descends, cette pauvre bête a une vie.", "Tu as atterri depuis longtemps. Tu comptes habiter là-haut ?", "Atterri ! J'ai payé un aller simple, alors file." },
  FABRICA  = { "Travail terminé. Relance ou range-moi ça.", "Tout est prêt et tu as disparu. Qui ramasse, moi ?", "Fini ! Un outil qui dort ne remplit pas les poches." },
  VIDA     = { "Assez dormi. Debout !", "En pleine forme et toujours assis. Quel gâchis.", "Fini le goûter ! Au travail." },
  GRUPO    = { "On t'appelle ! Cours, personne ne t'attendra.", "Tout ce temps à attendre et tu files maintenant ? Accepte !", "Le groupe est prêt. Il ne manque que toi, comme toujours." },
  CONVITE  = { "Quelqu'un te demande. Je ne suis pas ta secrétaire.", "Regarde l'écran ! On attend ta réponse.", "Clique avant qu'on change d'avis sur toi." },
  SUSSURRO = { "On te parle. Réponds, malpoli !", "{q} t'a écrit. Je n'ai pas lu. Bon, si.", "Un message de {q}. Ignorer les gens, c'est vilain." },
  APANHA   = { "On te tape dessus et tu regardes ton téléphone. Reviens !", "Tu prends une raclée ! Je ne paie pas les réparations.", "Lâche ça et bats-toi ! Les fantômes ne font pas de quêtes." },
  CAINDO   = { "Le jeu va te mettre dehors ! Bouge un doigt !", "Encore un peu et on te montre la porte. Allez !", "Tu vas décrocher ! Fais un saut, que je voie ça." },
  SUGERE   = { "Pas d'idée, hein ? J'ai fouillé tes affaires. Choisis.", "J'ai lu ton journal et j'y ai trouvé du travail. Choisis.", "J'ai fait la liste pour toi, fainéant. Tu n'as qu'à cliquer." },
}

UI.esES = {
  "Concentración", "Modo: %s", "Vete a hacer otra cosa. Yo vigilo el juego y te llamo.", "Llámame cuando", "Cómo llamarme", "Parpadear el icono de WoW", "Quedarse hasta que me mueva", "Solo si llevo parado", "Misiones listas",
  "Vuelo terminado", "Fabricación lista", "Vida y maná llenos", "Grupo, cola o lista", "Invitación o comercio", "Susurro", "Me pegan y estoy parado", "A punto de caer",
  "Mientras paseabas:", "Tu vuelo ha llegado", "La fabricación terminó", "Ya has descansado", "Te llama tu grupo", "Hay una solicitud", "%s te ha susurrado", "Algo te está pegando", "Te van a desconectar",
  "¿Cómo quieres que trabaje?", "Elige ya. Luego puedes cambiarlo en los ajustes.", "Me tienes encima.", "Pregunto a qué has venido\nTe riño si te entretienes\nGrito si te quedas parado\nTe recuerdo los descansos", "Ve a lo tuyo, yo te llamo.", "Vuelo terminado\nFabricación lista\nAlguien te busca\nAlgo te está pegando", "Reparar, bolsas llenas y misiones listas: aviso en los dos.",
  "Sonidos activados", "¿Sin ideas? Haz clic", "Otras", "Sugerencias al entrar", "Entregar %s", "Entregar %d misiones en %s", "Entregar %d misiones", "Terminar %s", "Subir %s hasta %d", "Ver al instructor de %s", "Subir con XP de descanso", "Mira todo lo que se acumuló:", "Hay una versión nueva: %s (tienes la %s). Actualízala en CurseForge.", "Hacer misiones en %s",
}
F.esES = {
  VOO      = { "¡Ya llegamos! Baja, que el bicho tiene cosas que hacer.", "Aterrizaste hace rato. ¿Piensas vivir ahí arriba?", "¡En tierra! Pagué solo la ida, así que andando." },
  FABRICA  = { "Trabajo hecho. Pon más o guarda eso.", "Todo listo y tú desaparecido. ¿Quién lo recoge, yo?", "¡Terminado! Herramienta parada no llena el bolsillo." },
  VIDA     = { "Ya has descansado de sobra. ¡Arriba!", "Lleno de vida y sigues sentado. Qué desperdicio.", "¡Se acabó la merienda! A trabajar." },
  GRUPO    = { "¡Te llaman! Corre, que a ti no te espera nadie.", "¿Tanto rato en la cola y ahora desapareces? ¡Acepta!", "El grupo está listo. Solo faltas tú, como siempre." },
  CONVITE  = { "Alguien te busca. Yo no soy tu secretaria.", "¡Mira la pantalla! Esperan tu respuesta.", "Haz clic antes de que se arrepientan." },
  SUSSURRO = { "Te están hablando. ¡Contesta, maleducado!", "{q} te ha escrito. No lo he leído. Bueno, sí.", "Mensaje de {q}. Ignorar a la gente está muy feo." },
  APANHA   = { "Te están pegando y tú con el móvil. ¡Vuelve!", "¡Menuda paliza! Esa reparación no la pago yo.", "¡Suelta eso y pelea! Los fantasmas no hacen misiones." },
  CAINDO   = { "¡El juego te va a echar! ¡Mueve un dedo!", "Un poco más y te ponen en la calle. ¡Venga!", "¡Que te caes! Da un salto, que yo lo vea." },
  SUGERE   = { "Sin ideas, ¿eh? Ya miré tus cosas. Elige una.", "Cotilleé tu diario y encontré trabajo. Elige.", "Ya te hice la lista, vago. Solo tienes que hacer clic." },
}

UI.ruRU = {
  "Фокус", "Режим: %s", "Займись своими делами. Я слежу за игрой и позову.", "Звать, когда", "Как звать", "Мигать значком WoW", "Ждать, пока не двинусь", "Только если стою", "Готовые задания",
  "Полёт окончен", "Изготовление окончено", "Здоровье и мана полны", "Группа или очередь", "Приглашение, обмен", "Шёпот", "Бьют, а я стою", "Скоро отключит",
  "Пока ты гулял:", "Полёт окончен", "Изготовление окончено", "Ты отдохнул", "Тебя зовёт группа", "На экране запрос", "Тебе шепчет %s", "Тебя кто-то бьёт", "Тебя сейчас отключит",
  "Как мне работать?", "Выбирай живее. Потом можно сменить в настройках.", "Я стою у тебя над душой.", "Спрашиваю о планах\nРугаю, если тянешь время\nКричу, если застыл в бою\nНапоминаю о перерывах", "Иди по делам, я позову.", "Полёт окончен\nИзготовление окончено\nТебя зовут\nТебя бьют", "Ремонт, полные сумки и готовые задания: напомню в обоих.",
  "Звуки включены", "Нет идей? Выбирай", "Другие", "Советы при входе", "Сдать: %s", "Сдать задания: %d (%s)", "Сдать задания: %d", "Закончить: %s", "Прокачать: %s до %d", "К учителю: %s", "Качаться с бонусом отдыха", "Смотри, сколько дел накопилось:", "Вышла новая версия: %s (у тебя %s). Обнови аддон на CurseForge.", "Выполнять задания: %s",
}
F.ruRU = {
  VOO      = { "Прилетели! Слезай, у зверюги свои дела.", "Давно приземлились. Ты там жить собрался?", "Сели! Я платила в один конец, шевелись." },
  FABRICA  = { "Работа сделана. Ставь ещё или убирай.", "Всё готово, а тебя нет. Кто собирать будет, я?", "Готово! От лежачего инструмента карман не полнеет." },
  VIDA     = { "Хватит отдыхать. Встал!", "Здоров как бык, а всё сидит. Какое расточительство.", "Перекус окончен! За работу." },
  GRUPO    = { "Тебя зовут! Бегом, ждать никто не будет.", "Столько стоял в очереди и пропал? Соглашайся!", "Группа готова. Как всегда, нет только тебя." },
  CONVITE  = { "Тебя там ищут. Я тебе не секретарша.", "Глянь на экран! Люди ждут ответа.", "Жми скорее, пока не передумали." },
  SUSSURRO = { "С тобой говорят. Ответь, невежа!", "{q} пишет тебе. Я не читала. Ладно, читала.", "Письмо от {q}. Молчать в ответ некрасиво." },
  APANHA   = { "Тебя бьют, а ты в телефоне. Вернись!", "Тебя колотят! За ремонт я платить не буду.", "Бросай всё и дерись! Призраки задания не делают." },
  CAINDO   = { "Игра тебя сейчас выгонит! Шевельни пальцем!", "Ещё чуть-чуть, и выставят за дверь. Живо!", "Сейчас вылетишь! Подпрыгни, чтоб я видела." },
  SUGERE   = { "Нет идей, да? Я порылась в твоих вещах. Выбирай.", "Заглянула в твой журнал и нашла работу. Выбирай!", "Я уже составила список за тебя, лентяй. Просто щёлкни." },
}

UI.zhCN = {
  "专注", "模式：%s", "去忙别的吧，我盯着游戏，有事叫你。", "什么时候叫我", "怎么叫我", "闪烁魔兽图标", "停留到我移动为止", "静止多久才叫", "已完成的任务",
  "飞行到达", "制造完成", "生命和法力已满", "队伍、排队、就位确认", "邀请、召唤或交易", "密语", "站着挨打", "即将掉线",
  "你溜达的时候：", "飞行到达了", "制造完成了", "你休息好了", "队伍在叫你", "屏幕上有请求", "%s密语了你", "有东西在打你", "你快要掉线了",
  "你想让我怎么干活？", "快选。以后可以在设置里改。", "我紧紧盯着你。", "问你来干什么\n磨蹭就骂你\n拉怪发呆就吼你\n提醒你休息", "忙你的去，有事我叫你。", "飞行到达\n制造完成\n有人找你\n有东西在打你", "修理、背包满和任务完成：两种模式都会提醒。",
  "开启声音", "没主意？点一个", "换一批", "登录时给建议", "交任务：%s", "交%d个任务（%s）", "交%d个任务", "完成：%s", "把%s练到%d", "去找%s训练师", "趁双倍经验升级", "看看攒了多少事：", "有新版本：%s（你的是%s）。请到CurseForge更新。", "去%s做任务",
}
F.zhCN = {
  VOO      = { "到了！快下来，人家坐骑也有事要忙。", "早就落地了，你打算住在上面？", "落地了！我只买了单程票，快走。" },
  FABRICA  = { "活干完了。要么接着做，要么收起来。", "东西都好了，人却没影了。谁来收拾，我吗？", "做完了！工具闲着，口袋可不会鼓。" },
  VIDA     = { "歇够了，起来！", "精神饱满还坐着，真浪费。", "点心时间结束！回去干活。" },
  GRUPO    = { "有人叫你！快跑，没人会等你。", "排了那么久，关键时刻人没了？快接受！", "队伍齐了，就差你一个，老样子。" },
  CONVITE  = { "有人找你。我可不是你的秘书。", "看屏幕！人家等着你回话呢。", "快点，趁人家还没后悔。" },
  SUSSURRO = { "有人跟你说话，快回，没礼貌！", "{q}给你发了消息。我没看。好吧，我看了。", "{q}有话找你。不理人可不好看。" },
  APANHA   = { "有东西在打你，你还在玩手机。快回来！", "你在挨揍！修理费我可不出。", "放下那个，快打！鬼魂可做不了任务。" },
  CAINDO   = { "游戏要把你踢出去了！动动手指！", "再等会儿就要请你出门了，快！", "要掉线了！跳一下给我看看。" },
  SUGERE   = { "没主意吧？我翻过你的东西了，挑一个。", "我偷看了你的日志，活儿多着呢。挑吧。", "清单都替你列好了，懒骨头，点一下就行。" },
}

UI.zhTW = {
  "專注", "模式：%s", "去忙別的吧，我盯著遊戲，有事叫你。", "什麼時候叫我", "怎麼叫我", "閃爍魔獸圖示", "停留到我移動為止", "靜止多久才叫", "已完成的任務",
  "飛行抵達", "製造完成", "生命和法力已滿", "隊伍、排隊、準備確認", "邀請、召喚或交易", "密語", "站著挨打", "即將斷線",
  "你閒晃的時候：", "飛行抵達了", "製造完成了", "你休息好了", "隊伍在叫你", "畫面上有請求", "%s密語了你", "有東西在打你", "你快要斷線了",
  "你想讓我怎麼做事？", "快選。之後可以在設定裡改。", "我緊緊盯著你。", "問你來做什麼\n拖拉就罵你\n開怪發呆就吼你\n提醒你休息", "忙你的去，有事我叫你。", "飛行抵達\n製造完成\n有人找你\n有東西在打你", "修理、背包滿和任務完成：兩種模式都會提醒。",
  "開啟音效", "沒主意？點一個", "換一批", "登入時給建議", "交任務：%s", "交%d個任務（%s）", "交%d個任務", "完成：%s", "把%s練到%d", "去找%s訓練師", "趁休息加成升級", "看看積了多少事：", "有新版本：%s（你的是%s）。請到CurseForge更新。", "去%s做任務",
}
F.zhTW = {
  VOO      = { "到了！快下來，人家坐騎也有事要忙。", "早就落地了，你打算住在上面？", "落地了！我只買了單程票，快走。" },
  FABRICA  = { "活做完了。要嘛繼續做，要嘛收起來。", "東西都好了，人卻不見了。誰來收，我嗎？", "做完了！工具閒著，口袋可不會鼓。" },
  VIDA     = { "歇夠了，起來！", "精神飽滿還坐著，真浪費。", "點心時間結束！回去工作。" },
  GRUPO    = { "有人叫你！快跑，沒人會等你。", "排了那麼久，關鍵時刻人不見？快接受！", "隊伍齊了，就差你一個，老樣子。" },
  CONVITE  = { "有人找你。我可不是你的秘書。", "看畫面！人家等著你回話呢。", "快點，趁人家還沒後悔。" },
  SUSSURRO = { "有人跟你說話，快回，沒禮貌！", "{q}傳了訊息給你。我沒看。好吧，我看了。", "{q}有話找你。不理人可不好看。" },
  APANHA   = { "有東西在打你，你還在滑手機。快回來！", "你在挨揍！修理費我可不出。", "放下那個，快打！鬼魂可做不了任務。" },
  CAINDO   = { "遊戲要把你踢出去了！動動手指！", "再等一下就要請你出門了，快！", "要斷線了！跳一下給我看看。" },
  SUGERE   = { "沒主意吧？我翻過你的東西了，挑一個。", "我偷看了你的日誌，活兒多著呢。挑吧。", "清單都替你列好了，懶骨頭，點一下就行。" },
}

UI.koKR = {
  "집중", "모드: %s", "가서 다른 일 해. 게임은 내가 보다가 부를게.", "이럴 때 불러줘", "부르는 방법", "WoW 아이콘 깜빡이기", "움직일 때까지 남기", "가만히 있은 시간", "완료한 퀘스트",
  "비행 도착", "제작 완료", "생명력과 마나 가득", "파티, 대기열, 준비", "초대, 소환, 거래", "귓속말", "가만히 맞는 중", "곧 접속 종료",
  "딴짓하는 동안:", "비행이 끝났어", "제작이 끝났어", "다 쉬었어", "파티가 불러", "화면에 요청이 있어", "%s 님의 귓속말", "누가 널 때려", "곧 접속이 끊겨",
  "내가 어떻게 일할까?", "빨리 골라. 나중에 설정에서 바꿀 수 있어.", "네 옆에 딱 붙어 있을게.", "뭐 하러 왔는지 물어봐\n늑장 부리면 혼내\n전투 중 멈추면 소리쳐\n쉬는 시간 알려줘", "볼일 봐, 내가 부를게.", "비행 도착\n제작 완료\n누가 널 찾아\n누가 널 때려", "수리, 가득 찬 가방, 완료 퀘스트는 둘 다 알려줘.",
  "소리 켜기", "생각 안 나? 하나 골라", "다른 것", "접속할 때 추천", "퀘스트 보고: %s", "퀘스트 %d개 보고 (%s)", "퀘스트 %d개 보고", "마무리: %s", "%s %d까지 올리기", "전문 기술 상급자 찾기: %s", "휴식 경험치로 레벨 올리기", "이것 봐, 밀린 게 이렇게 많아:", "새 버전이 나왔습니다: %s (현재 %s). CurseForge에서 업데이트하세요.", "%s에서 퀘스트 하기",
}
F.koKR = {
  VOO      = { "다 왔다! 내려, 그 녀석도 할 일이 있어.", "착륙한 지가 언젠데. 거기서 살 거야?", "도착! 편도 요금만 냈으니까 얼른 움직여." },
  FABRICA  = { "일 끝났다. 더 하든가 치우든가.", "다 됐는데 어디 갔어? 누가 치워, 내가?", "완성! 노는 연장은 주머니를 못 채워." },
  VIDA     = { "충분히 쉬었지. 일어나!", "기운이 넘치는데 아직도 앉아 있네. 아깝다.", "간식 시간 끝! 일하러 가." },
  GRUPO    = { "널 부른다! 뛰어, 아무도 안 기다려줘.", "그렇게 줄 서 놓고 지금 사라져? 얼른 수락해!", "파티 준비 끝. 너만 없네, 늘 그렇듯이." },
  CONVITE  = { "누가 널 찾아. 난 네 비서가 아니야.", "화면 좀 봐! 대답 기다리잖아.", "마음 바뀌기 전에 얼른 눌러." },
  SUSSURRO = { "누가 말 걸잖아. 대답해, 버릇없기는!", "{q}한테 메시지 왔어. 난 안 읽었어. 아니, 읽었어.", "{q}의 전언이야. 무시하는 건 보기 안 좋아." },
  APANHA   = { "누가 널 때리는데 휴대폰만 보고 있어. 돌아와!", "얻어맞고 있잖아! 수리비는 내가 안 내.", "그거 놓고 싸워! 유령은 퀘스트 못 해." },
  CAINDO   = { "게임이 널 쫓아내기 직전이야! 손가락 좀 움직여!", "조금만 더 있으면 문밖이야. 어서!", "곧 끊긴다! 한 번 뛰어봐, 내가 보게." },
  SUGERE   = { "생각이 안 나지? 네 물건 좀 뒤져 봤다. 하나 골라.", "네 일지를 훔쳐봤더니 할 일이 쌓였더라. 골라.", "목록은 내가 다 써 놨다, 게으름뱅이. 누르기만 해." },
}

UI.itIT = {
  "Concentrazione", "Modalità: %s", "Vai a fare altro. Il gioco lo guardo io e ti chiamo.", "Chiamami quando", "Come chiamarmi", "Lampeggia l'icona di WoW", "Resta finché non mi muovo", "Solo se fermo da", "Missioni pronte",
  "Volo arrivato", "Creazione finita", "Vita e mana pieni", "Gruppo, coda, appello", "Invito o scambio", "Sussurro", "Colpito e fermo", "Quasi disconnesso",
  "Mentre eri a spasso:", "Il volo è arrivato", "La creazione è finita", "Hai riposato", "Il gruppo ti chiama", "C'è una richiesta", "%s ti ha sussurrato", "Qualcosa ti colpisce", "Stai per cadere",
  "Come vuoi che lavori?", "Scegli, su. Puoi cambiare dopo nelle impostazioni.", "Ti sto col fiato sul collo.", "Chiedo che sei venuto a fare\nTi sgrido se perdi tempo\nUrlo se ti blocchi\nTi ricordo le pause", "Fai le tue cose, ti chiamo io.", "Volo arrivato\nCreazione finita\nQualcuno ti cerca\nQualcosa ti colpisce", "Riparazioni, borse piene e missioni pronte: avviso in entrambe.",
  "Suoni attivi", "Nessuna idea? Clicca", "Altri", "Suggerimenti all'accesso", "Consegna %s", "Consegna %d missioni a %s", "Consegna %d missioni", "Finisci %s", "Porta %s a %d", "Vai dall'istruttore: %s", "Sali con l'esperienza da riposo", "Guarda quanta roba si è accumulata:", "È uscita una nuova versione: %s (hai la %s). Aggiornala su CurseForge.", "Fai missioni a %s",
}
F.itIT = {
  VOO      = { "Arrivati! Scendi, quella bestia ha da fare.", "Sei atterrato da un pezzo. Vuoi vivere lassù?", "Atterrato! Ho pagato solo l'andata, muoviti." },
  FABRICA  = { "Lavoro finito. Mettine altri o metti via.", "Tutto pronto e tu sparito. Chi raccoglie, io?", "Finito! Attrezzo fermo non riempie la tasca." },
  VIDA     = { "Hai riposato abbastanza. In piedi!", "Pieno di vita e ancora seduto. Che spreco.", "Finita la merenda! Al lavoro." },
  GRUPO    = { "Ti chiamano! Corri, nessuno ti aspetta.", "Tutto quel tempo in coda e sparisci ora? Accetta!", "Il gruppo è pronto. Manchi solo tu, come sempre." },
  CONVITE  = { "Qualcuno ti cerca. Non sono la tua segretaria.", "Guarda lo schermo! Aspettano una risposta.", "Clicca prima che cambino idea su di te." },
  SUSSURRO = { "Ti stanno parlando. Rispondi, maleducato!", "{q} ti ha scritto. Non l'ho letto. E va bene, sì.", "Messaggio di {q}. Ignorare la gente è brutto." },
  APANHA   = { "Ti stanno picchiando e tu col telefono. Torna!", "Le stai prendendo! Quella riparazione non la pago io.", "Molla tutto e combatti! I fantasmi non fanno missioni." },
  CAINDO   = { "Il gioco ti sta per buttare fuori! Muovi un dito!", "Ancora un po' e ti mostrano la porta. Dai!", "Stai per cadere! Fai un salto, che lo veda." },
  SUGERE   = { "Nessuna idea, eh? Ho frugato tra le tue cose. Scegline una.", "Ho sbirciato nel tuo diario e ho trovato lavoro. Scegli.", "La lista te l'ho già fatta io, pigrone. Basta un clic." },
}
UI.esMX, F.esMX = UI.esES, F.esES

local cod = (GetLocale and GetLocale()) or "enUS"
local ui, fl = UI[cod] or UI.enUS, F[cod] or F.enUS
for i, k in ipairs(CHAVES) do ns.L[k] = ui[i] or UI.enUS[i] end
ns.L.MODE_ALT = "Alt+Tab" -- igual em todos os idiomas
for k, v in pairs(fl) do ns.FALAS[k] = v end

if FOCO_I18N_TEST then ns.AT_TESTE = { UI = UI, F = F, CHAVES = CHAVES } end
