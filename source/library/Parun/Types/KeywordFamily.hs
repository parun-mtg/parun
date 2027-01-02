{-# LANGUAGE Safe #-}

module Parun.Types.KeywordFamily where

-- | CR 702: which keyword a Parun.Types.Keyword is, with its payload dropped:
-- what card text means by "a creature with toxic", as against "a creature with
-- toxic 2". The CR draws this line itself (CR 702.14a, 702.164a).
--
-- One constructor per payload-carrying Keyword constructor, whether or not a
-- card names it yet, and none for the nullary ones but Trample, whose variant
-- is a second nullary keyword (CR 702.19c), and JumpStart, which
-- Parun.Types.ZonePermission.using names: any other nullary family would give
-- "a creature with flying" two spellings.
data KeywordFamily
  = -- | CR 702.6a: equip [cost].
    Equip
  | -- | CR 702.11d: hexproof from [quality].
    Hexproof
  | -- | CR 702.14a: "[type]walk".
    Landwalk
  | -- | CR 702.16a: protection from [quality].
    Protection
  | -- | CR 702.19a, 702.19c: trample and its variant trample over planeswalkers.
    Trample
  | -- | CR 702.21a: ward [cost].
    Ward
  | -- | CR 702.22b: "bands with other [quality]".
    BandsWithOther
  | -- | CR 702.23a: rampage N.
    Rampage
  | -- | CR 702.24a: cumulative upkeep [cost].
    CumulativeUpkeep
  | -- | CR 702.27a: buyback [cost].
    Buyback
  | -- | CR 702.29a: cycling [cost], and CR 702.29e's typecycling.
    Cycling
  | -- | CR 702.30a: echo [cost].
    Echo
  | -- | CR 702.32a: fading N.
    Fading
  | -- | CR 702.33a: kicker [cost], CR 702.33c's multikicker and CR 702.33h's sticker kicker.
    Kicker
  | -- | CR 702.34a: flashback [cost].
    Flashback
  | -- | Flashforward [cost] (Boltfire).
    Flashforward
  | -- | CR 702.196a: beam me up [cost].
    BeamMeUp
  | -- | CR 702.37a: morph [cost].
    Morph
  | -- | CR 702.38a: amplify N.
    Amplify
  | -- | CR 702.41a: affinity for [text].
    Affinity
  | -- | CR 702.51a: convoke, by tapping or by untapping.
    Convoke
  | -- | CR 702.42a: entwine [cost].
    Entwine
  | -- | CR 702.43a: modular N.
    Modular
  | -- | CR 702.45a: bushido N.
    Bushido
  | -- | CR 702.46a: soulshift N.
    Soulshift
  | -- | CR 702.47a: splice onto [quality] [cost].
    Splice
  | -- | CR 702.48a: [quality] offering.
    Offering
  | -- | CR 702.49a: ninjutsu [cost], and CR 702.49d's commander ninjutsu.
    Ninjutsu
  | -- | Ustujnin [cost] (Reverse Ninja).
    Ustujnin
  | -- | CR 702.52a: dredge N.
    Dredge
  | -- | CR 702.54a: bloodthirst N, and CR 702.54b's bloodthirst X.
    Bloodthirst
  | -- | CR 702.62a: suspend N--[cost].
    Suspend
  | -- | CR 702.63a: vanishing N.
    Vanishing
  | -- | CR 702.58a: graft N.
    Graft
  | -- | CR 702.64a: absorb N.
    Absorb
  | -- | CR 702.65a: aura swap [cost].
    AuraSwap
  | -- | CR 702.67a: fortify [cost].
    Fortify
  | -- | CR 702.68a: frenzy N.
    Frenzy
  | -- | CR 702.70a: poisonous N.
    Poisonous
  | -- | CR 702.72a: champion an [object].
    Champion
  | -- | CR 702.74a: evoke [cost].
    Evoke
  | -- | CR 702.75a: hideaway N.
    Hideaway
  | -- | CR 702.76a: prowl [cost].
    Prowl
  | -- | CR 702.77a: reinforce N-[cost].
    Reinforce
  | -- | CR 702.82a: devour N.
    Devour
  | -- | CR 702.84a: unearth [cost].
    Unearth
  | -- | Fossilize [cost] (Sue, Everlasting Dinosaur).
    Fossilize
  | -- | CR 702.128a: embalm [cost].
    Embalm
  | -- | CR 702.129a: eternalize [cost].
    Eternalize
  | -- | CR 702.86a: annihilator N.
    Annihilator
  | -- | CR 702.87a: level up [cost].
    LevelUp
  | -- | CR 702.104a: tribute N.
    Tribute
  | -- | CR 702.107a: outlast [cost].
    Outlast
  | -- | CR 702.109a: dash [cost].
    Dash
  | -- | CR 702.112a: renown N.
    Renown
  | -- | CR 702.113a: awaken N--[cost].
    Awaken
  | -- | CR 702.120a: escalate [cost].
    Escalate
  | -- | CR 702.122a: crew N.
    Crew
  | -- | CR 702.124i: partner—[text], whichever of the four (CR 702.124n).
    PartnerText
  | -- | CR 702.124j: partner with [name], whichever name (CR 702.124n).
    PartnerWith
  | -- | CR 702.123a: fabricate N.
    Fabricate
  | -- | CR 702.130a: afflict N.
    Afflict
  | -- | CR 702.135a: afterlife N.
    Afterlife
  | -- | CR 702.138a: escape--[cost].
    Escape
  | -- | CR 702.94a: miracle [cost].
    Miracle
  | -- | CR 702.162a: more than meets the eye [cost].
    MoreThanMeetsTheEye
  | -- | CR 702.164a: toxic N.
    Toxic
  | -- | CR 702.165a: backup N.
    Backup
  | -- | CR 702.168a: disguise [cost].
    Disguise
  | -- | CR 702.152a: blitz [cost].
    Blitz
  | -- | CR 702.117a: surge [cost].
    Surge
  | -- | CR 702.137a: spectacle [cost].
    Spectacle
  | -- | CR 702.173a: freerunning [cost].
    Freerunning
  | -- | CR 702.133a: jump-start, named by a permission to cast a card using it (Jiffy, Vehicle Repairer).
    JumpStart
  | -- | CR 702.170a: plot [cost].
    Plot
  | -- | CR 702.171a: saddle N.
    Saddle
  | -- | CR 702.143a: foretell [cost].
    Foretell
  | -- | CR 702.139a: companion--[condition].
    Companion
  | -- | CR 702.103a: bestow [cost].
    Bestow
  | -- | CR 702.160a: prototype [cost] -- [power]\/[toughness].
    Prototype
  | -- | CR 702.140a: mutate [cost].
    Mutate
  | -- | CR 702.157a: squad [cost].
    Squad
  | -- | CR 702.175a: offspring [cost].
    Offspring
  | -- | CR 702.174a: gift a [something].
    Gift
  | -- | CR 702.56a: replicate [cost].
    Replicate
  | -- | CR 702.59a: recover [cost].
    Recover
  | -- | CR 702.60a: ripple N.
    Ripple
  | -- | CR 702.153a: casualty N.
    Casualty
  | -- | CR 702.187b / 702.187c: mayhem, with a cost or without.
    Mayhem
  | -- | CR 702.35a: madness [cost].
    Madness
  | -- | CR 702.97a: scavenge [cost].
    Scavenge
  | -- | CR 702.141a: encore [cost].
    Encore
  | -- | CR 702.148a: cleave [cost].
    Cleave
  | -- | CR 702.96a: overload [cost].
    Overload
  | -- | CR 702.194a: teamwork N.
    Teamwork
  | -- | CR 702.188a: web-slinging [cost].
    WebSlinging
  | -- | CR 702.190a: sneak [cost].
    Sneak
  | -- | CR 702.181a: mobilize N.
    Mobilize
  | -- | CR 702.189a: firebending N.
    Firebending
  | -- | CR 702.119a: emerge [cost].
    Emerge
  | -- | CR 702.53a: transmute [cost].
    Transmute
  | -- | CR 702.71a: transfigure [cost].
    Transfigure
  | -- | CR 702.185a: warp [cost].
    Warp
  | -- | CR 702.146a: disturb [cost].
    Disturb
  | -- | CR 702.180a: harmonize [cost].
    Harmonize
  | -- | CR 702.176a: impending N--[cost].
    Impending
  | -- | CR 702.151a: reconfigure [cost].
    Reconfigure
  | -- | CR 702.167a: craft with [materials] [cost].
    Craft
  | -- | Alchemy's specialize [cost].
    Specialize
  | -- | Augment [cost].
    Augment
  | -- | Motivate [cost].
    Motivate
  | -- | Ransom--[cost].
    Ransom
  | -- | CR 717.2: a class level bar, whatever its level (CR 717.2c).
    ClassLevel
  | -- | CR 701.43d: exert, gated or not.
    Exert
  | -- | Sunimret's reverse miracle [cost].
    ReverseMiracle
  | -- | Biting Remark's scrycast [cost].
    Scrycast
  deriving (Bounded, Enum, Eq, Ord, Show)
