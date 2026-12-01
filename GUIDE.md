# Sylvanistas: how to use it, from the Guild Master to the Forsaken

## Start here (five minutes)

1. **Install** from the CurseForge app (search *Sylvanistas*), then **restart the game**.
2. **Log in** on your Horde character in <Sylvanistas> or <Sylvanistas Underground>.
3. **Say Yes** on the privacy page that opens, at least to *Share my zone and layer* and *Layer help*.
4. **Open the window:** `/syl`, the minimap button, or **Shift-J**.

Then try these:

| Try this | How |
|---|---|
| **Talk to the whole guild network** | `/sy hello!`, or `/sy` alone for the Chat tab |
| **Jump to the Guild Master's layer** | go to their zone, then the swirling portal on the **Shadows** tab (`/syl hop`) |
| **Get a party going** | **Screams** tab → **Gather Party**, or **Party Scream** so solo guildmates get a Join button |
| **Find a group** | **Shadows** → **Board** → **Raise a flag** (dungeon, raid or layer) |
| **Share your camp** | light a campfire and click **Share camp**: a campfire shows on every guildmate's map |
| **Find a crafter** | **Shadows** → **Crafters** → **Ask who can make an item…** (you're listed yourself when you open a profession) |
| **Help a lowbie** | **Regalia** → **Fellow Forsaken**: guildmates below your level in your zone |
| **Find people to group with** | **Nearby** → **Search**: everyone in your zone or near your level, guild or not |
| **Call a rare** | target a rare enemy, then **Screams** → **Revenant Call** |
| **See your week** | **Shadows** → **Your week** |

Stuck? `/syl help` lists every command, `/sy help` the chat ones, and `/syl bug` makes a report to send.
That's all you need. The rest of this guide is reference: read it when you want to know more.

---

Read **Part 1** whatever your rank, then your own part.

| Your place in <Sylvanistas> | Read |
|---|---|
| Everyone | [Part 1: Getting started](#part-1-getting-started-everyone) and [Part 2: The Forsaken](#part-2-the-forsaken-every-member) |
| Officers (guild ranks 0 and 1) | + [Part 3: Dark Rangers](#part-3-dark-rangers-officers) |
| Helpers the Guild Master names | + [Part 4: Banshees](#part-4-banshees) |
| The guild master (Steveo Rino) | + [Part 5: The Guild Master](#part-5-the-guild-master) |
| The addon keeper (Danzig Gloomvein) | + [Part 6: The addon keeper](#part-6-the-addon-keeper) |

> **Who is who in the addon:** in Sylvanistas and Sylvanistas Underground the ranks are **Guild Master** (rank 0),
> **Dreadguard** (rank 1, the moderators), **Valkyr** (rank 2, the recruiters) and **Forsaken**. In other Sylvanistas
> guilds, the guild master is a **Darkcaller**, rank 1 are its **Dark Rangers** (officers) and rank 2 its **Valkyr**. **Banshees** are
> helpers the Guild Master names in the addon. Valkyr (in every guild) get join requests first and open the portal for new
> recruits. The Guild Master leads <Sylvanistas> (mains); its alt branch <Sylvanistas Underground> (alts), led by Gage Gloomvein, is one house with it.
> **The Forsaken** are everyone. The addon gives powers by **rank position**, not rank name.

---

## Part 1: Getting started (everyone)

1. **Install.** The easiest way is the **CurseForge app** (or WowUp), from the guild's CurseForge link
   (https://www.curseforge.com/wow/addons/sylvanistas-guild): it keeps the addon updated. By hand: download **Sylvanistas_CF_<version>.zip** from CurseForge or the
   GitHub Releases page and unzip it into `World of Warcraft/_forever_/Interface/AddOns/`, so you
   get an `AddOns/Sylvanistas/` folder. Then **restart the game** (not just `/reload`).
   (Never GitHub's green "Code → Download ZIP": its folder has the wrong name and the game skips it.)
2. **Log in** on your Horde character in <Sylvanistas>. On any other character the addon stays idle.
3. **Answer the privacy page.** It opens by itself after login (or type `/syl privacy`).
   Each line stays **off until you say Yes**. For layer hop, say **Yes** to:
   - **Share my zone and layer**
   - **Layer help** (lets others ask you for an invite to your layer)
   - **Chats**, **Party invites** and your **Crafters** listing are already on; **Auto-join parties** if you'd like to join without the popup
4. **Open the window:** type `/syl`, click the minimap button, or press **Shift-J** (Shift + your guild
   key; pick your own in the game's Key Bindings, under **Sylvanistas**).
5. **Check it works:** `/syl status`. You should see your guild, the channel, and your layer
   once you have looked at an NPC.
6. **Check your version:** the first line of `/syl status` (or the AddOns list on the character
   screen) should say **1.3.0** or newer. The newest features (race portraits, camps on the map) need 1.3.0 on both ends.
   From 1.2.2, when two or more guildmates run a newer version than you, one line in chat says so:
   *"Sylvanistas is on version X (you are on Y). Please update on CurseForge."*
   After each update a short **"What's new"** letter shows once, a few seconds after login;
   `/syl letters` (or `/syl whatsnew`) opens it again any time.

> **If the privacy page comes back after a login**, answer it again.
> `/syl backup` copies your settings as text; `/syl restore` pastes them back.

---

## Part 2: The Forsaken (every member)

### Layer hop
- **Join the Guild Master's layer:** go to their zone, then click the **swirling portal** next to the search box on the
  **Shadows** tab (or type `/syl hop`).
- **What happens:** a member on their layer gets your request and invites you, the game moves you to their layer,
  and the addon takes you out of the group.
- **Help others:** in Sylvanistas and Sylvanistas Underground, helping is **on**: your add-on invites members of
  either guild on its own when they ask (`/syl layerhelp off` stops it). Players of other guilds get a window to click.
- Your layer is read from nearby NPCs: **target or mouse over an NPC** if the addon doesn't know it yet.

### Parties
**Needs version 1.2.0 or newer**, for the leader and for everyone invited. Older copies don't see
it and can't be invited by it.

Party invites are **on by default** (since 1.3.0); Auto-join stays off until you turn it on. Both
switches are behind the **cog** on the **Screams** tab, on the privacy page, and in commands. The
three party buttons sit on the **Screams** tab, next to Revenant Call and Gathering.

| Want to… | Do |
|---|---|
| Stop (or allow) guildmates inviting you when you're solo | Screams → cog → **Party invites from guildmates**, or `/syl party off` / `on` |
| Join those invites without the popup | Screams → cog → **Auto-join those invites**, or `/syl partyauto on` |
| Gather a party (up to 5) of solo guildmates in your zone | **Screams** → **Gather Party**, or `/syl party gather` |
| Tell solo guildmates here you're forming a party | **Screams** → **Party Scream**, or `/syl party scream <note>`. They get a small window with a **Join** button. |

- **You see what happens.** Each click shows a small silver window (and a chat line): who is being
  invited, how many can answer your Scream, or why nobody can. Then one for each answer: joined,
  declined, already in a group, or wants to join from your Scream.
- The buttons show their state: **Scream 1:42** while you wait for the next one,
  **Inviting (2)** while invites are out. Hover a button to see how many guildmates in your zone
  take invites right now.
- Invites go one at a time: same layer first, then closest level, with a healer kept in. Joining
  a party also moves you to the leader's layer.
- Nobody is invited (or auto-joins) **in a dungeon, in combat, while Busy** (`/dnd`), or when already grouped.
- Party invites are shared over **guild chat only**.
- A **Party Scream** can be sent once every 2 minutes. Only guildmates who are **solo, in the same
  zone, and have party invites on** get its **Join** window (it stays 30 seconds).

### The Crypt
- **Hover the minimap button** for the totals and how many guildmates are online with the addon.
- **Click a part of a guild's row:** the **name** opens it in **Shadows**; **Members** opens your
  guild's full member list (another guild: what its report holds); **Online** shows who is online and
  where; the **Darkcaller** opens their card. Each part lights up under the mouse and says where it goes.
- **Column titles** sort the list; the sorted one stays lit with ▲ or ▼, and a second click reverses it.
- A line that ends with an **i** has more to say: hover it.
- **Search (1.4.0):** finds guilds, their leaders and officers, and **any member of your own guild, online or not** (online first). Other guilds' offline members can't be found: the game only gives add-ons your own guild's roster.
- **The chart (1.4.0)** under the two house guilds: a **bone** dot for Sylvanistas' members and a **crimson** one for Sylvanistas Underground's each day (the left scale), and a **blue-purple** line through the day's **peak online** (the right scale, 0-60 until a peak passes it). 30 days, oldest at the left; today's peak is written by its dot, hover for the last week in numbers. Kept on **your** computer: a day you weren't online has no dot.

### Regalia (the tabard tab)
It celebrates who wears the Sylvanistas tabard; nobody is ever listed for not wearing it.
| Want to… | Do |
|---|---|
| Find guildmates in your zone below your level, to help kill their mobs (no group or chat needed) | **Fellow Forsaken** button: a list, nearest first ("fighting" when they're in combat). On your map: a **tabard** for those wearing it, a **violet arrow** on the minimap for those who aren't. Your guild only; anyone can say no in `/syl privacy` |
| See who wears it most | **Loyalists**: seen in the tabard on 3 different days or more (a tabard mark by their name) |
| Count tonight's regalia | the top of the tab: how many, and where |

What it shows is what **your own** addon saw around you; nothing is sent. Not wearing the tabard?
Once a login, one friendly line reminds you, to you alone. `/syl inspect` opens the tab.

When the Guild Master or an officer calls **Assemble the Loyal**, a Scream with a map pin says where:
come in your tabard.

### Nearby (find people to group with)
The spyglass tab lists everyone the game's /who finds, guild or not, with class and level: a quick way to pull a group
together out in the world. Members of Sylvanistas and Sylvanistas Underground get their own section on top.
- **The first button picks what to search:** *My zone*, *My level* (3 levels either side of yours, anywhere) or *Zone + level*.
- **Search** runs one /who (the game allows one every 10 seconds). /who lists 50 players at most: when there are more,
  the button says **Search more**, and each click searches the next level range and adds who it finds.
- **On each row:** **Whisper**, and **Invite** (click it twice: the first click asks "Sure?"). Officers who can invite to
  the guild also get **Recruit** on players in no guild, the same two clicks. Click a name for their card, right-click for a menu.
- Nobody is told you searched, and nothing found is saved. Players not in a Sylvanistas guild get this tab too.
- **Beside the small chat (1.3.7):** the spyglass in the small chat's title bar opens Nearby in a small window of its own, next to the chat (Crafters or Nearby, one at a time). Right-click the spyglass for the whole add-on on its Nearby tab.

### Chat
| Type | To |
|---|---|
| `/sy <text>` | every Sylvanistas member with the addon |
| `/sy` alone | opens or closes the **Chat** tab (`/sy open`, `/sy close`: just that; `/sy help`: the chat commands) |
| Click **[Sylvanistas]**, **[Dark Rangers]** or **[Darkcallers]** before a line | opens the Sylvanistas window's Chat tab on that channel (only channels you may write in) |
| `/syl mute sylvanistas` | hides that channel from your chat window |

These chats are **not private**: never type passwords or secrets there. Whispers you start from the add-on
(a crafter, a Board card) open its own small window; the game shows them where it puts whispers.

The **Chat** tab reads like a messenger: your lines on the right in the channel's colour, everyone
else's on the left with their race portrait (a class badge in its corner) and name, the time inside each bubble, **Today** /
**Yesterday** between days, and a red **New messages** line over what came since you last looked.
Type in the box at the bottom and press **Enter** or **Send**. Scrolled up while lines arrive? The
**"N new"** button takes you back down.

**Mentions.** Write `@` and the start of a name in the Chat tab's box: guildmates' names are offered
(click one, or **Tab** for the first). When a line names **you** (or your main or an alt), with `@` or
without:
- a small card slides out **beside the minimap** (who, which channel, what they said) with a soft
  sound; several roll up one after another, three at most on screen, "+N more" for the rest.
  Hover to pause them, click one to open it in the Chat tab, **Dismiss all** to clear the bunch;
- in a dungeon or while Busy they **wait**, and play when you're out;
- the minimap button shows a **red count** until you've read them, and the line has a **gold edge**
  in the chat;
- the **@** button on the Chat tab's top row lists all your mentions from every channel (your last
  50); click one to see it in its channel.

Your own add-on spots your names; nothing extra is sent. Turn the cards off in the Chat tab's cog
(**Mentions beside the minimap**) or with `/syl mentions off`; the sound alone in the Screams cog.
The cards stay 6 seconds and show above other add-ons' notices. **Drag** one to move them anywhere;
`/syl mentions reset` puts them back by the minimap.

**See-through.** Pick **100% 85% 70% 55% 40%** on the line above the messages, or click the **Chat**
tab again while it's open to step through. The window's background and the bubbles fade; the text,
names and borders stay solid. Other tabs stay solid.

**The small chat (1.3.4).** The round Sylvanistas button with a chat bubble, by the game's chat
(above PUG Social's, if you have it, and above Guild Master Forever's when that one shows), opens the chat on its own in a small window over your chat:
just the lines and the box to write in. Drag it, size it from its corner; it remembers. The
**Professions** icon in its title bar opens the **Crafters** board beside it (its X closes it; the
chat's X closes both). The round logo, or a right-click on the button, opens the whole add-on.
The button's bubble **pulses red** when someone writes while the chat is closed, until you open it.

**Talk without /sy (1.3.5).** Press **Ctrl+Enter**: the small chat opens with the cursor in its box.
Type, press Enter; it goes to [Sylvanistas]. Tick **Auto-close** in its title bar (right of the
logo; red off, purple on) to have it close once you send, like the game's chat box. Another key:
Key Bindings → **Sylvanistas** → *Talk in the Sylvanistas chat*. (The game's own chat tab still
needs `/sy`: Sylvanistas never touches the game's chat box, so `/cast` and the rest keep working.)

### Screams (map calls)
Officers and the Guild Master send **Screams**. You'll see a message, hear a sound and see a map marker:
- **Revenant Call:** any member targets a **rare** (or tougher) enemy and calls (`/syl rise`, or the Screams tab). Everyone sees a **skull** on the map; members in that zone or the next one over get an alert window. The skull goes when the target dies, or after 5 minutes.
- **Gathering:** meet here (dungeon run, raid, guild event). Lasts 30 minutes.
- **Banshee Scream:** an announcement from the Guild Master or the Dark Rangers.
- **Assemble the Loyal:** tabards on, gather here (Regalia tab).

All current Screams are on the **Screams** tab (`/syl screams`).

**Officer musters** are quieter: no sound, no alert, no map pin. They're listed in **Shadows** →
**Officer musters** (`/syl musters`) for 20 minutes: the zone, what it's for, and how many Forsaken are there.

### When the Guild Master asks something
- **Voice of the Forsaken** (polls): a window pops up, so tick your answer. Prefer chat only? `/syl voice off`.
- **Conclave:** when the Guild Master holds a conclave, a line appears if you're in their zone. Click it to ask to speak with them.
  When they call you, they may add a short note: it stays in your log (`/syl log`).
- **Summon the Darkcallers:** a roll call for Darkcallers and Dark Rangers; answer **Present** or **Busy**.
- **Covenants:** the Guild Master's formal letters. Click **As you command** to acknowledge.

### Groups, crafting and more
| Want to… | Do |
|---|---|
| Form a dungeon group (1.4.0) | the **candle** in the small chat's title bar, or **Sylvanistas Dungeons** in the game's Looking For Group window (a candle tab on its right edge when the window has no room for the banner). Tick **your roles**, click a dungeon for your level, **Search**: Sylvanistas players whose level fits get a **role check** (the game's role icons, tick and **Join**). Answers fill your list as they come; the add-on picks a warlock of level 20+ first for dungeons of level 20 and up (summons), then a tank, a healer and damage. **Form group** sends the game's invites and tells the others the group is full. `/syl dungeon`; `/syl dungeon ask off` (or untick **Ask me when others search**) to never get role checks; `/syl dungeon test` shows you the role check without sending anything |
| Find a group | **Shadows** → **Board** → **Raise a flag**: pick a dungeon, a raid or a layer (PvP on PvP realms), add a note. **Lower my flag** takes it down. Or `/syl lfg dungeon` / `/syl lfg off` |
| Share a camp | place a campfire and click **Share camp** (crafting the kit doesn't ask), or **Board** → **Drop a camp**. A campfire shows where you stand on every guildmate's world map and minimap. **1.4.0:** sit at your camp a minute and what its features do (your **Camp Benefits**) shows on its card and pin for everyone. **Take down my camp** removes it; `/syl camps ask off` stops the question |
| See the guild's week | `/syl week` (events, and signups for them); **The week** on the Board has the numbers |
| Your week at a glance | `/syl brief`: **Guild Life** first, then **Your week, in five lines** (next event, what's open, guildmates online, a sister guild on your layer, whether you're up to date). Share it from the top line: **Share to Sylvanistas** or **Guild Chat** |
| Who's at level 60 | **Shadows**: **Max level** (click it to open the names); the **Level race** under it ranks those still climbing |
| Find a crafter | **Shadows** → **Crafters** → **Ask who can make an item…**, or `/syl craft <item>`; click a crafter to see their recipes. Names in parchment are Sylvanistas, in blood red Sylvanistas Underground |
| See what a recipe takes | hover its item: **Materials**, with how many you hold (bags and bank) |
| Ask a crafter for a recipe | click its item under them: a whisper opens already written (item, recipe, materials) for you to send. With the small chat open, **shift-click** puts "@name [item]" in its box instead. **Whisper <name>** under a profession asks them to open it, so their recipes show |
| List your professions | just open a profession: it's listed. The Sylvanistas icon on the profession window (top right) lists or unlists that one; **Go private** on the Crafters page (type PRIVACY) takes you off |
| Link your alts | a character in **Sylvanistas Underground** is asked once, at login, to link with your Sylvanistas character (one click). Otherwise `/syl alt add <name>` on your main, then log the alt and confirm. Linked alts show "Ana's alt" in the lists |
| See Raid Loot (raid decisions and points) | `/syl loot` |
| Ask the moderators for help | `/syl helpme <question>` |

### Quiet and privacy
| Want to… | Do |
|---|---|
| Silence alert sounds | `/syl sound off` (or one kind: `/syl sound rise off`) |
| Hold alerts in dungeons | on by default (`/syl alerts quiet`) |
| Ignore a player | `/syl block <name>` |
| Hide lines with a word | `/syl filter add <word>` |
| Change what you share | `/syl privacy` |

**Groups for your officers (1.3.7; both house guilds since 1.3.8).** When you've been in a group for 5 minutes or more with players
of a Sylvanistas guild, your add-on tells your guild's officers: when it started, how long it lasted,
and which Sylvanistas players were in it. In Sylvanistas and Sylvanistas
Underground it also goes on the hidden channel, so the officers of both hear it. No zone, position or
chat goes with it, and only officers' add-ons keep it. Officers use it to see who groups with the guild, for promotions. It's on unless you
switch off **Groups with Sylvanistas players** in `/syl privacy`. You can still be counted when a
guildmate's add-on names you.

### Something's wrong?
1. `/syl status` shows what the addon sees.
2. `/syl bug` opens a report you can copy. Post it as a new issue at https://github.com/swiftyPigeon/Sylvanistas_Addon/issues (or hand it to the addon keeper).
   Its **Clear report** button (type CLEAR) empties it, so the next report shows only what happens after.
   Neither shows the guild's channel key.

| You see | It means |
|---|---|
| *"Sylvanistas is on version X (you are on Y). Please update on CurseForge."* | two or more guildmates run a newer version: update, then restart the game |
| *"Sylvanistas is locked: your guild has no key yet."* (a grey key in the header) | this computer has no channel key, so the add-on sends nothing on the network. It asks your guild at login and again whenever an officer comes online; the key turns gold within seconds. Still grey a few minutes after an officer came online? `/syl bug` **before** you `/reload`, and send it to your officers |
| *"Rebuilding the census…"* | normal for a few minutes after login |
| A line ending in an **i** | hover it for the rest |

---

## Part 3: Dark Rangers (officers)

> In <Sylvanistas> and <Sylvanistas Underground>, rank 1 is the **Dreadguard**: the officer tools below, plus the moderators' (hiding a player from the network, the shared word filter, help requests, the Answers button).

Officers are guild **ranks 0 and 1**. Everything in Part 2, plus:

### Seal the guild channel (do this once, together)
Until it's sealed, anyone who joins the hidden channel by name can read the census.
1. Agree on **one secret** (20+ characters; easier: `/syl key rotate` makes one nobody types) with the Guild Master and the other Dark Ranger, **privately**.
2. One of you types `/syl key <secret>`.
3. Members online move at once; others get the key at login **from any Dark Ranger who is online**.
4. Check with `/syl status`: it should say **channel sealed**.
5. If the key is lost (everyone logged off) or `/syl status` says **public**, the first Dark Ranger
   online types `/syl key <the same secret>`. **The same secret, or the guild splits in two.**

**If the key leaks:** the Guild Master presses **Rotate the Forsaken's key** on the **Sanctum**: a new key nobody sees, for every Sylvanistas guild they pick. A Dreadguard's `/syl key rotate` moves **their own guild alone** to a new channel, away from the other Sylvanistas guilds: keep it for when the Guild Master can't be reached, and have them rotate for everyone soon after.

**A guildmate whose key is grey** doesn't need a rotation: any officer online with the key answers their add-on by itself.

**A whole guild without the key (1.4.0)**, e.g. a new Sylvanistas guild, or one whose officers were all offline at a rotation: one of its officers (rank 0-1) **clicks the grey key** (or `/syl key ask [name]`) and asks the **Guild Master**, **Gage Gloomvein** or **any Gloomvein**, who must be online. They get a pop-up and click **Check and send**: their add-on runs /who on the asker and whispers the key only if the asker is really in that guild and it's a Sylvanistas guild. The asker's add-on then hands it to their guild. Nobody types or sees the key.

### Send Screams
| Scream | How |
|---|---|
| **Revenant Call** (any member) | target a rare (or tougher) enemy, then `/syl rise <note>` or the button on the **Screams** tab |
| **Gathering** | `/syl gather <note>` or the button on the **Screams** tab |
| **Banshee Scream** | the button on the **Screams** tab (the Guild Master and the Dark Rangers) |
| Preview only you see | add `test`: `/syl rise test` |

### Officers' chat and tools
| Want to… | Do |
|---|---|
| Invite every solo guildmate in the zone who takes party invites | **Screams** → **Gather the zone**, or `/syl party zone`. Past five, you're asked to turn the group into a raid. |
| Talk to officers and Darkcallers | `/syd <text>` (Dark Ranger channel) |
| See who's been away | `/syl inactive 7` (or 14, 30). Removing someone takes a confirm, one per click. |
| Call a quiet muster to your zone for your own guild (20 minutes, no alert or map pin) | **Shadows** → **Officer musters** → **Call a muster**, or `/syl musters`. **End my muster** stops it early. |
| Call the guild together in regalia | **Assemble the Loyal** (Regalia tab): a Scream with a map pin, tabards on; your Fellow Forsaken then counts who came in regalia (guild masters, and the Guild Master's officers) |
| Check a player's gear | target them in range, `/syl gear` |
| Write Raid Loot decisions and points | **Shadows** tab, **Raid Loot** (`/syl loot`): click a raid drop, pick who gets it and why |
| Answer recruits | a recruit's request shows **Invite** and **Decline** buttons. A recruit the moderators took off the network shows who, when and why first; you still choose. |
| Remove a member or change a rank | the game's own guild window, as usual (the addon no longer gets in the way) |
| See who groups with the guild (for promotions) | a small number left of each name on the **Guilds** page (and in the game's guild roster): how many groups of 5+ minutes that member was in with a Sylvanistas player, the last 4 weeks. **Members** page → **Grouped with Sylvanistas (4 weeks)**: everyone ranked, with how many different guildmates and days. Hover for who told it. |

**Reading the grouping counts.** They're a **minimum**: a group counts only when someone in it runs
Sylvanistas 1.3.7 or later (1.3.8 for the other house guild's officers to hear it) and shares (members without the add-on are counted when grouped with
someone who has it). The same guildmates grouping again within 30 minutes count once; a group
with someone else, however soon after, is a new group. Alts count with their main, by linked
alts or a guild or officer note such as "alt of Name" or "Alt - Name". A note that only says **ALT**
(or "alt - bank") goes under the one guildmate with the same second name whose note isn't alt; with none
or several, it isn't guessed. Sessions **told by others** weigh more than ones
only the member told: the tooltip shows both, and from how many different members. Where your add-on
watched the roster, reports from someone shown offline at the time are dropped. Officers' add-ons
share what they've heard with each other, so counts fill in for officers who were away.
**Sylvanistas and Sylvanistas Underground count together:** officers of either guild see both, and an
alt's groups in one count for its linked main in the other. Each add-on re-tells its recent groups
after login (the last week's 10 newest), so an officer who was off can still hear them.

---

## Part 4: Banshees

The Guild Master names you on their **Sanctum** tab. You then see the **Sanctum** tab and can, for them:

| Tool | Where |
|---|---|
| **Summon Darkcallers** (roll call) | **Shadows** tab |
| **Voice of the Forsaken** (polls) | **Voice of the Forsaken** tab |
| **Agenda** (events on the guild's week) | **Agenda** button on the **Sanctum**, e.g. `Sat 20:00 Raid night` |
| **Officer musters** for every Sylvanistas guild | **Shadows** → **Officer musters**, or `/syl musters` |
| **Portal** (pins a guild on top for recruits, 2 hours) | **Shadows** tab, recruiting |
| **Pin a line** for every member, 2 hours | `/syl pin <text>`; `/syl pin off` |
| **Hide a player** from all addon screens | `/syl netoff <name>: <reason>`; `/syl neton <name>` |
| **Gather the zone** (party, then raid) | **Screams** → **Gather the zone**, or `/syl party zone` |

---

## Part 5: The Guild Master

Everything above, plus tools only they have. Their character is **Steveo Rino**; the addon
calls them **Guild Master** and puts their **crown** on the map.

### First steps
1. **Seal the channel** with the Dark Rangers (Part 3).
2. **Name your Banshees:** **Sanctum** tab → **Banshees**.
3. **Show your crown** on the map (the **Sanctum** tab), so members can find you and hop to your layer.
   On your layer and not in a group? The addon may offer to **invite people who want to join your layer**:
   say yes to let it handle that.

### The Guild Master's tools
| Tool | What it does |
|---|---|
| **Hold Conclave** (**Sanctum**) | members in your zone queue to speak with you; you call them one by one |
| **Covenants** | formal letters to the Darkcallers, the Dark Rangers or everyone, signed by you |
| **Voice of the Forsaken** | quick polls, 2 to 6 answers |
| **Agenda / the week** | dated events with signups (raid night, etc.) |
| **Banshee Scream** | a free-text announcement shown to every member |
| **Gather the zone** (**Screams**, or `/syl party zone`) | invites every guildmate solo in your zone who takes party invites; past five, you're asked to turn the group into a raid |
| **Call with a note** (**Sanctum**, while holding Conclave) | calls someone with a short line that stays in their log |
| **Officer musters** (`/syl musters`) | a quiet 20-minute call to your zone for every Sylvanistas guild (the Banshees too) |
| **Thank the Loyal** (Regalia) | names your Loyalists in guild chat, with thanks for wearing the colors |
| **Portal** | sends new recruits to a guild for 2 hours |
| **Treasury** (**Treasury** tab) | give a member of Sylvanistas the guild rank **Treasurer**: their add-on keeps the treasury's book (gold and items given to them by trade or mail are donations) and the bank snapshot. You choose what members see: the balance, the donor ranking, the book |
| **Add-on versions** (**Sanctum**) | who in your guild is up to date and who is behind; click one to ask them to update, or ask everyone behind |
| **Key rotation** | **Sanctum** (or `/syl key rotate`): a new channel key nobody sees |

The **Regalia** tab only celebrates the tabard: who wears it, never who doesn't. There is no tabard
inspection and no list of players caught without it.

### Safeguards against a toxic branch guild
The addon keeper switches these in a release. The channel lock is on since 1.3.9 (the network is sealed); the blocked list is empty until you need it:
| Setting | What it does |
|---|---|
| `ns.REQUIRE_KEY = true` (**on since 1.3.9**) | a guild or a computer without your channel key gets no network (census, chats, Screams, map, layer hop between guilds), only its own roster, and sees *"Sylvanistas is locked"*. **Seal the channel first** (Part 3). |
| `ns.BLOCKED_GUILDS` | guilds cut off for good by exact name; never your own guild |

To admit a branch guild, whisper the key to its guild master; they type `/syl key <key>` once and
their guild gets it. To drop one, **Key rotation** and leave that guild out.

---

## Part 6: The addon keeper

Danzig Gloomvein has the **Workshop** tab:
- **Roll call:** which versions members run, and what errors they hit.
- **Please update:** a fixed reminder sent to a player on an old version.
- **`/syl released`:** once CurseForge has approved a version, mark it as out: members behind it are
  told to update while you're online.
- **Bug reports:** members can send theirs to you in game while you're online.

**Releasing an update:** change the version in `Core.lua` (`ns.VERSION`) and in `Sylvanistas.toc`
together, using plain rising numbers. The current version is **1.3.0**; the next must be higher,
e.g. `1.3.1` for fixes or `1.4.0` for new features (the add-on compares each number: 1.3.10 is newer than 1.3.9). Each release also gets a "What's new" letter: its version in
`Letters.lua` (`Letters.LIST`), and in `Locales.lua` a headline, a subsection title and its points
(`L.LETTER_<version>_HEADLINE`, `_TITLE` and the points, one per line starting with "- "). After a release, the **Workshop** roll call shows who
has updated: the **Ask to update** button nudges everyone behind, and clicking a player's line asks
that player alone. Only the keeper, the Guild Master and the moderators can ask.

---

## Not switched on yet
| Feature | Why |
|---|---|
| **Treasury, Bank** | set up at launch: the Treasurer is the guild rank **Treasurer** (`ns.TREASURY_OFF = true` in `Core.lua` until then) |
| **Discord Link** | needs a Discord bot |
| **Key required, guild block list** | built, off until the Guild Master needs them (Part 5) |

## Quick reference
| Command | Who | What |
|---|---|---|
| `/syl` | all | open or close the window (`/syl open`, `/syl close`) |
| `/syl status` | all | what the addon sees |
| `/syl privacy` | all | sharing switches |
| `/syl hop` | all | ask for an invite to the Guild Master's layer |
| `/syl layerhelp on` | all | let others ask you for invites |
| `/syl layerauto on` | all | invite trusted askers without a window |
| `/sy` / `/syd` / `/sydc` | all / Dark Ranger / Darkcallers | chats |
| `/syl screams` | all | the Screams tab |
| `/syl voice on/off` | all | polls in a window, or in chat only |
| `/syl lfg …`, `/syl week` | all | the Board, the week |
| `/syl dungeon`, `/syl dungeon ask on` / `off`, `/syl dungeon test` | all | the Group Finder; role checks on or off; preview a role check |
| `/syl camp [note]` / `off` | all | drop your camp / take it down |
| `/syl craft <item>` | all | who can make it |
| `/syl inspect` | all | the Regalia tab |
| `/syl party on/off` | all | take party invites when solo, or not |
| `/syl partyauto on/off` | all | join those invites without the popup |
| `/syl party gather` / `scream` | all | gather a party / Party Scream |
| `/syl party zone` | Dark Ranger, Banshees, Guild Master | gather the whole zone |
| `/syl rise` | anyone | Revenant Call (target a rare or tougher enemy) |
| `/syl gather` | Dark Rangers, Dreadguards | Gathering |
| `/syl key <secret>` | Dreadguards, Dark Rangers | seal the channel |
| `/syl key rotate` | Guild Master | new channel key |
| `/syl key ask [name]` | officers of a guild without the key | ask the Guild Master, Gage or a Gloomvein for it |
| `/syl pin <text>` | Guild Master, Banshees | pin a line for 2 hours |
| `/syl netoff <name>: <reason>` | Guild Master, Dreadguards, Banshees | hide a player from all addon screens |
| `/syl released` | addon keeper | mark the version CurseForge approved |
| `/syl bug` | all | a bug report to copy |
| `/syl letters` (or `/syl whatsnew`) | all | what's new in each version |
| `/syl brief` | all | your week, in five lines (the Board has the week's numbers) |
| `/syl musters` | all | officer musters (officers, the Guild Master and the Banshees call them) |
| `/syl hotkey on/off` | all | the Shift-J shortcut |
| `/syl help` / `/sy help` | all | every command / the chat ones, in chat |
