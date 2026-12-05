-- Original curated route summaries; no external addon/database required.
-- Data snapshot 2026-12-01. Forever records: wowhead.com/forever; routes:
-- wowforever.fit/attunements/ and wofwforever.com/en/questlines/.
-- Legacy entries are not claims of live raid availability.
KSAttunements = KSAttunements or {}
local A=KSAttunements
local function q(id,name,where,task) return {kind='quest',id=id,name=name,where=where,task=task} end
local function k(id,name,where,task) return {kind='item',id=id,name=name,where=where,task=task} end
A.routes={
 {id='onyxia_h',title="Onyxia's Lair",reward='Drakefire Amulet',category='Raid',faction='Horde',level=55,key=16309, note='Personal raid access; all three initial skull trials can be done in any order.',steps={
 q(98325,'Blood and Thunder','Warlord Goretooth - Kargath, Badlands','Speak with Goretooth; start the expedition.'),
 q(4903,"Warlord's Command",'Goretooth - Kargath / LBRS','Defeat Omokk, Voone and Wyrmthalak; recover the documents.'),
 q(4941,"Eitrigg's Wisdom",'Goretooth / Orgrimmar','Speak to Eitrigg, then Thrall.'),
 q(4974,'For The Horde!','Thrall - Orgrimmar / UBRS','Bring back Rend Blackhand\'s head.'),
 q(6566,'What the Wind Carries','Thrall - Orgrimmar','Listen to Thrall.'),
 q(6567,'The Champion of the Horde','Thrall / Desolace','Find Rexxar on the road.'),
 q(6568,'The Testament of Rexxar','Rexxar / Sorrow Hill, WPL','Deliver the testament to Myranda the Hag.'),
 q(6569,'Oculus Illusions','Myranda / UBRS','Collect Black Dragonspawn Eyes and return.'),
 q(6570,'Emberstrife','Myranda / Dustwallow Marsh','Use the disguise and speak with Emberstrife.'),
 q(6582,'The Test of Skulls, Scryer','Emberstrife / Winterspring','Obtain Scryer\'s skull.'),
 q(6583,'The Test of Skulls, Somnus','Emberstrife / Swamp of Sorrows','Obtain Somnus\'s skull.'),
 q(6584,'The Test of Skulls, Chronalis','Emberstrife / Tanaris','Obtain Chronalis\'s skull.'),
 q(6585,'The Test of Skulls, Axtroz','Emberstrife / Wetlands','Obtain Axtroz\'s skull after the first three trials.'),
 q(6601,'Ascension...','Emberstrife / Desolace','Bring the dull amulet to Rexxar.'),
 q(6602,'Blood of the Black Dragon Champion','Rexxar / UBRS','Loot Drakkisath\'s blood; return to Rexxar.')}},
 {id='onyxia_a',title="Onyxia's Lair",reward='Drakefire Amulet',category='Raid',faction='Alliance',level=48,key=16309,note='Personal raid access; several BRD trips and a final UBRS run.',steps={
 q(4182,'Dragonkin Menace','Helendis Riverhorn - Morgan\'s Vigil','Kill the required dragonkin in Burning Steppes.'),
 q(4183,'The True Masters (1)','Helendis Riverhorn / Lakeshire','Deliver the letter to Magistrate Solomon.'),
 q(4184,'The True Masters (2)','Magistrate Solomon / Stormwind','Take the plea to Bolvar.'),
 q(4185,'The True Masters (3)','Bolvar - Stormwind','Speak to Lady Katrana Prestor, then Bolvar.'),
 q(4186,'The True Masters (4)','Bolvar / Lakeshire','Return the decree to Solomon.'),
 q(4223,'The True Masters (5)','Solomon / Morgan\'s Vigil','Report to Marshal Maxwell.'),
 q(4224,'The True Masters (6)','Maxwell - Burning Steppes','Speak to Ragged John and return.'),
 q(4241,'Marshal Windsor','Maxwell / BRD prison','Find Windsor in his cell.'),
 q(4242,'Abandoned Hope','Windsor / Morgan\'s Vigil','Report to Maxwell before hunting the note.'),
 q(4264,'A Crumpled Up Note','BRD mobs / Windsor','Loot the note and turn it in to Windsor.'),
 q(4282,'A Shred of Hope','Windsor - BRD','Recover information from Angerforge and Argelmach.'),
 q(4322,'Jail Break!','Windsor - BRD / Maxwell','Escort Windsor out and report to Maxwell.'),
 q(6402,'Stormwind Rendezvous','Maxwell / Stormwind gates','Speak to Squire Rowe to meet Windsor.'),
 q(6403,'The Great Masquerade','Windsor - Stormwind','Escort Windsor to the keep; speak with Bolvar.'),
 q(6501,"The Dragon's Eye",'Bolvar / Mazthoril, Winterspring','Find Haleh via the rune in the cave.'),
 q(6502,'Drakefire Amulet','Haleh / UBRS','Loot Drakkisath\'s blood and return to Haleh.')}},
 {id='brd',title='Blackrock Depths',reward='Shadowforge Key',category='Dungeon',level=48,key=11000,note='Interior shortcut, not required to enter BRD.',steps={
 q(3802,'Dark Iron Legacy (1)','Franclorn Forgewright - Blackrock Mountain','Speak to the ghost at the central tomb while dead.'),
 q(3801,'Dark Iron Legacy (2)','Franclorn / Blackrock Depths','Kill Fineous Darkvire; take Ironfel to the monument at the Shrine of Thaurissan.')}},
 {id='strat',title='Stratholme',reward='Key to the City',category='Dungeon',level=58,key=12382,note='Service entrance and gates; main entrance does not need this key.',steps={
 k(12382,'Loot Key to the City','Magistrate Barthilas - Stratholme','Enter with a group, defeat the Magistrate and loot the key. No quest required.')}},
 {id='ubrs',title='Upper Blackrock Spire',reward='Seal of Ascension',category='Dungeon',level=57,key=12344,note='Group door access; one holder can open the door.',steps={
 q(4742,'Seal of Ascension (1)','Scarshield Infiltrator / Vaelan - LBRS','Collect an Unadorned Seal and the three clan gemstones; turn in.'),
 q(4743,'Seal of Ascension (2)','Vaelan / Emberstrife - Dustwallow','Use quest items to forge the seal with dragon fire; return to Vaelan.')}},
 {id='scholo_a',title='Scholomance',reward='Skeleton Key',category='Dungeon',faction='Alliance',level=50,key=13704,note='Gate key; other opening methods may work. Start at Chillwind Camp. Optional travel breadcrumbs are not counted.',steps={
 q(5092,'Clear the Way','Commander Ashlam Valorfist - Chillwind Camp','Defeat the required undead near Andorhal.'),
 q(5097,'All Along the Watchtowers','Commander Ashlam Valorfist - Chillwind Camp','Mark the four towers in Andorhal.'),
 q(5533,'Scholomance','Commander Ashlam Valorfist - Chillwind Camp','Speak with Alchemist Arbington.'),
 q(5537,'Skeletal Fragments','Alchemist Arbington - Chillwind Camp','Collect 15 fragments from undead.'),
 q(5538,'Mold Rhymes With...','Arbington / Gadgetzan','Bring the mold request and 15 gold to Krinkle Goodsteel.'),
 q(5801,'Fire Plume Forged','Krinkle / Un\'Goro Crater','Bring 2 Thorium Bars; forge the key at Fire Plume Ridge.'),
 q(5803,"Araj's Scarab",'Arbington / Andorhal','Kill Araj with a group and collect the scarab.'),
 q(5505,'The Key to Scholomance','Chillwind Camp','Complete the final hand-in for the key.')}},
 {id='scholo_h',title='Scholomance',reward='Skeleton Key',category='Dungeon',faction='Horde',level=50,key=13704,note='Gate key; other opening methods may work. Start at the Bulwark. Optional travel breadcrumbs are not counted.',steps={
 q(5096,'Scarlet Diversions','High Executor Derrington - The Bulwark','Burn the Scarlet Crusade command tent and plant the banner.'),
 q(5098,'All Along the Watchtowers','High Executor Derrington - The Bulwark','Mark the four towers in Andorhal; check local prerequisites.'),
 q(838,'Scholomance','High Executor Derrington - The Bulwark','Speak with Apothecary Dithers.'),
 q(964,'Skeletal Fragments','Apothecary Dithers - The Bulwark','Collect 15 fragments from undead.'),
 q(5514,'Mold Rhymes With...','Dithers / Gadgetzan','Bring the mold request and 15 gold to Krinkle Goodsteel.'),
 q(5802,'Fire Plume Forged','Krinkle / Un\'Goro Crater','Bring 2 Thorium Bars; forge the key at Fire Plume Ridge.'),
 q(5804,"Araj's Scarab",'Dithers / Andorhal','Kill Araj with a group and collect the scarab.'),
 q(5511,'The Key to Scholomance','The Bulwark','Complete the final hand-in for the key.')}},
 {id='dm',title='Dire Maul',reward='Crescent Key',category='Dungeon',level=54,key=18249,note='North and West doors; East is accessible without the key.',steps={k(18249,'Loot Crescent Key','Pusillin - Dire Maul East','Follow and speak to Pusillin until he attacks; defeat him and loot the key.')}},
 {id='sm',title='Scarlet Monastery',reward='The Scarlet Key',category='Dungeon',level=30,key=7146,note='Access to locked wings; also useful for Stratholme.',steps={k(7146,'Loot The Scarlet Key','Doan\'s Strongbox - Library','Defeat Arcanist Doan and open the strongbox.')}},
 {id='gnomer',title='Gnomeregan',reward='Workshop Key',category='Dungeon',level=29,key=6893,note='Back entrance shortcut.',steps={k(6893,'Loot Workshop Key','Electrocutioner 6000 - Gnomeregan','Defeat Electrocutioner 6000 and loot the key.')}},
 {id='mara',title='Maraudon',reward='Scepter of Celebras',category='Dungeon',level=41,key=17191,note='Portal shortcut to the inner falls, not an entrance requirement.',steps={q(7044,'Legends of Maraudon','Cavindra - orange entrance','Collect the rod from Noxxion and diamond from Lord Vyletongue; defeat Celebras.'),q(7046,'The Scepter of Celebras','Celebras the Redeemed - Maraudon','Complete the ritual and receive the scepter.')}},
 {id='brd_prison',title='BRD Prison',reward='Prison Cell Key',category='Dungeon',level=48,key=11140,note='Prison cell access; useful for Windsor and other quests.',steps={k(11140,'Loot Prison Cell Key','High Interrogator Gerstahn - BRD','Defeat Gerstahn in the detention block and loot the key.')}},
 {id='dalaran_a',title='City of Dalaran',reward='Dalaran Sewer Key',category='Dungeon',faction='Alliance',level=30,key=277507,note='Key is granted at the entrance before the dungeon quest is finished.',steps={q(92432,'An Alarming Request','Emissary Jacques - Southshore','Report to Image of Archmage Modera near the sewer entrance.'),k(277507,'Obtain Dalaran Sewer Key','Image of Archmage Modera - Silverpine','Speak to Modera and accept Heart of Disruption.')}},
 {id='dalaran_h',title='City of Dalaran',reward='Dalaran Sewer Key',category='Dungeon',faction='Horde',level=30,key=277507,note='First two quests can be done together; key is granted before the dungeon quest is finished.',steps={q(544,'Prison Break In','Magus Wordeen Voidglare - Tarren Mill','Recover the Bloodstone pieces at Lordamere Internment Camp.'),q(93680,'Key to the City','Magus Wordeen Voidglare - Tarren Mill','Retrieve the key from the Warden\'s Footlocker.'),q(545,'Dalaran Patrols','Magus Wordeen Voidglare - Tarren Mill','Defeat the required summoners and elemental slaves.'),q(92434,'Blood in the Streets','Magus Wordeen Voidglare / Silverpine','Report to Image of Archmage Modera.'),k(277507,'Obtain Dalaran Sewer Key','Image of Archmage Modera - Silverpine','Accept Heart of Disruption to receive the sewer key.')}},
 {id='mc',title='Molten Core',reward='Core teleport',category='Legacy',level=55,note='Legacy quest record only; Forever raid availability not confirmed.',steps={q(7848,'Attunement to the Core','Lothos Riftwaker - Blackrock Mountain','Collect the Core Fragment near the MC portal in BRD; return to Lothos.')}},
 {id='bwl',title='Blackwing Lair',reward='Orb of Command',category='Legacy',level=55,note='Legacy quest record only; Forever raid availability not confirmed.',steps={q(7761,"Blackhand's Command",'Scarshield Quartermaster - Blackrock Mountain','Loot the letter, defeat Drakkisath in UBRS and touch the orb behind him.')}}
}
