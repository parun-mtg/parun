{-# LANGUAGE Safe #-}

-- Instructions (CR 608.2c) as sentences: "Destroy target creature", "you gain 3
-- life", "target creature gets +2/+2 and gains trample until end of turn".
-- What is here is what speaks of quoted abilities or whole sentences, and so of
-- itself; each family of wordings has a module of its own.
module Parun.Oracle.Syntax.Effect where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Int as Int
import qualified Parun.Oracle.Reflexive as Reflexive
import qualified Parun.Oracle.SharedAmount as SharedAmount
import qualified Parun.Oracle.Syntax.Apiece as Apiece
import qualified Parun.Oracle.Syntax.Attaching as Attaching
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Chance as Chance
import qualified Parun.Oracle.Syntax.Changing as Changing
import qualified Parun.Oracle.Syntax.Choosing as Choosing
import qualified Parun.Oracle.Syntax.Combat as Combat
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Conditional as Conditional
import qualified Parun.Oracle.Syntax.Conjuring as Conjuring
import qualified Parun.Oracle.Syntax.Control as Control
import qualified Parun.Oracle.Syntax.Copying as Copying
import qualified Parun.Oracle.Syntax.Cost as Syntax.Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Counters as Counters
import qualified Parun.Oracle.Syntax.Dealing as Dealing
import qualified Parun.Oracle.Syntax.Doing as Doing
import qualified Parun.Oracle.Syntax.Doubling as Doubling
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Hand as Hand
import qualified Parun.Oracle.Syntax.InTurn as InTurn
import qualified Parun.Oracle.Syntax.KeywordAction as KeywordAction
import qualified Parun.Oracle.Syntax.Lending as Lending
import qualified Parun.Oracle.Syntax.Library as Library
import qualified Parun.Oracle.Syntax.Mana as Mana
import qualified Parun.Oracle.Syntax.Melding as Melding
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Offer as Offer
import qualified Parun.Oracle.Syntax.Paying as Paying
import qualified Parun.Oracle.Syntax.Payment as Payment
import qualified Parun.Oracle.Syntax.Perpetual as Perpetual
import qualified Parun.Oracle.Syntax.PhraseBook as PhraseBook
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Player as Player
import qualified Parun.Oracle.Syntax.Prevention as Prevention
import qualified Parun.Oracle.Syntax.Prompting as Prompting
import qualified Parun.Oracle.Syntax.Quotation as Quotation
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Replacement as Replacement
import qualified Parun.Oracle.Syntax.Restricting as Restricting
import qualified Parun.Oracle.Syntax.Retargeting as Retargeting
import qualified Parun.Oracle.Syntax.Return as Return
import qualified Parun.Oracle.Syntax.Rewording as Rewording
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Searching as Searching
import qualified Parun.Oracle.Syntax.Selecting as Selecting
import qualified Parun.Oracle.Syntax.Sentence as Sentence
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Status as Status
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Oracle.Syntax.Turn as Turn
import qualified Parun.Oracle.Syntax.Villainy as Villainy
import qualified Parun.Oracle.Syntax.Voting as Voting
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.BindAmount as BindAmount
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.Conjure as Conjure
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.Create as Create
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RiderObligation as RiderObligation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | An ability in quotation marks, which an instruction or a static ability gives,
-- or one Arena gives a name.
quotation :: Grammar [Modification.Modification Ability]
quotation =
  Grammar.choice
    [ Quotation.quotation activated modal,
      Grammar.exactly "double team" [Modification.GainAbility (GrantedAbility.Triggered Perpetual.doubleTeam)]
    ]

-- | A static ability's sentence, without its period.
statics :: Grammar Static.Statics
statics = Grammar.choice [Static.statics quotation, Lending.statics quotation]

-- | One instruction or more said in one breath: what is only stated first, then
-- 'statements' and 'commands'. The first that reads the words is preferred.
instruction :: Mood.Mood -> Grammar [Effect]
instruction mood =
  let wordings = case mood of
        Mood.Stated -> stated <> statements mood <> commands mood
        Mood.Offered ->
          [ Doing.housed (Pile.instruction Pile.Offered),
            Grammar.only Pile.turned
          ]
            <> commands mood
            <> [Player.performed quotation Mood.Second Reference.you]
        Mood.Had -> statements mood
   in reckoning . Grammar.distinct . Reference.wanting . Reference.noting (\es s -> s {Scope.trailing = Foldable.all Changing.modifying es}) $ if mood == Mood.Had then Grammar.choice wordings else Grammar.rather (Grammar.choice wordings) PhraseBook.instructions

-- | An instruction after the numbers its descriptions are measured against, which
-- are worked out before anything it does changes them (CR 608.2h).
reckoning :: Grammar [Effect] -> Grammar [Effect]
reckoning g =
  let bind (slot, q) = Effect.BindAmount (BindAmount.MkBindAmount q slot)
      binding e = case e of
        Effect.BindAmount (BindAmount.MkBindAmount q slot) -> Just (slot, q)
        _ -> Nothing
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (es, after, rest) <- Grammar.parse g s {Scope.reckoning = True} t
            let added = take (Foldable.length (Scope.reckoned after) - Foldable.length (Scope.reckoned s)) (Scope.reckoned after)
            pure (fmap bind (reverse added) <> es, after {Scope.reckoning = Scope.reckoning s}, rest),
          Grammar.render = \s es ->
            let (bound, others) = List.span (Maybe.isJust . binding) es
                back :: [(Text.Text, Scope.Scope)] -> [(Text.Text, Scope.Scope)]
                back = fmap (fmap (\after -> after {Scope.reckoning = Scope.reckoning s}))
             in back (Grammar.render g s {Scope.reckoning = True, Scope.reckoned = reverse (Maybe.mapMaybe binding bound) <> Scope.reckoned s} others)
                  -- One two of the instructions share is theirs to word.
                  <> (Monad.guard (SharedAmount.paired es) *> back (Grammar.render g s {Scope.reckoning = True} es))
                  -- These wordings say the numbers they bind.
                  <> (Monad.guard (not (Foldable.null bound)) *> back (Grammar.render (Grammar.choice [PhraseBook.instructions, Conjuring.crests]) s {Scope.reckoning = True} es))
        }

-- | What "you may" is never said of. A pile's words come first of all, a card in
-- a library not being returned.
stated :: [Grammar [Effect]]
stated =
  [ Grammar.only (Replacement.lasting instructing),
    Grammar.only Replacement.confines,
    Grammar.only Restricting.unprevented,
    Grammar.only Dealing.shieldless,
    Grammar.only Counters.suspending,
    Grammar.only Restricting.prohibited,
    Restricting.peaceful,
    Grammar.only Restricting.detained,
    Grammar.only Restricting.taxed,
    Grammar.only Restricting.dormant,
    Grammar.only Restricting.asleep,
    Grammar.only Restricting.barred,
    Lending.upcoming,
    Grammar.only Restricting.unblockable,
    Restricting.unblockedPair,
    Grammar.only Restricting.undefending,
    Grammar.only Restricting.harmless,
    Offer.offered,
    Offer.lent,
    Offer.released,
    Grammar.only Offer.diverted,
    Grammar.only Offer.uncast,
    Grammar.only Offer.singled,
    Grammar.only Offer.remembered,
    Grammar.only Restricting.elided,
    Combat.required,
    Combat.elided,
    Grammar.only Combat.obstructed,
    Grammar.only Combat.reselected,
    Grammar.only (Combat.diverted Mood.Stated),
    Grammar.only (Restricting.unimpeded False),
    Grammar.only (Combat.dispatched quotation),
    Grammar.only assailing,
    Grammar.only Combat.homing,
    Grammar.exactly "the Ring tempts you" [Effect.TemptWithTheRing],
    -- CR 732.1.
    Grammar.exactly "it becomes day" [Effect.ItBecomes (Just Daytime.Day)],
    Grammar.exactly "it becomes night" [Effect.ItBecomes (Just Daytime.Night)],
    Grammar.exactly "it stops being day or night" [Effect.ItBecomes Nothing],
    Grammar.only Voting.vote,
    Grammar.only Choosing.everyone,
    Return.regained,
    Grammar.only InTurn.paying,
    Grammar.only InTurn.putting,
    Selecting.selecting (Grammar.choice [Move.move, Status.status, Counters.counters]),
    Grammar.only Selecting.exhuming,
    Selecting.pared,
    Pile.scrutinized,
    Pile.regrouped,
    Selecting.repeated,
    Selecting.evening,
    Grammar.only Apiece.siding,
    Grammar.only Apiece.sorted,
    Grammar.only (Return.arrayed Apiece.raised),
    Apiece.spared,
    Grammar.only Selecting.wording,
    Grammar.only Turn.adding,
    Turn.refighting,
    Grammar.only Dealing.severally,
    Grammar.only Dealing.mutual,
    Grammar.only Dealing.massed,
    Grammar.only Doubling.mutual,
    Grammar.only Pile.turned,
    Grammar.only Pile.permitted,
    Offer.viewed,
    Grammar.only (Grammar.before "you may " Offer.casting),
    Grammar.only Offer.conceded,
    Pile.tidied,
    Grammar.only Choosing.retype,
    Grammar.only Hand.either_,
    Grammar.only (Move.exiling (Return.move Pile.Allowed)),
    struck,
    Grammar.only Static.entrant,
    Restricting.allowed,
    Grammar.only Retargeting.choosing,
    Grammar.only Static.unlimited,
    Changing.licid,
    Changing.assembled,
    Perpetual.sharing,
    Return.unveiled,
    Doing.housed (Pile.instruction Pile.Told),
    Doing.housed (Pile.instruction Pile.Allowed)
  ]

-- | What is said of someone or something: "you gain 3 life", "target creature
-- gets +1/+1".
statements :: Mood.Mood -> [Grammar [Effect]]
statements mood =
  [ Grammar.only (Doubling.totalling (mood == Mood.Had)),
    Grammar.only (Dealing.damage mood),
    Grammar.only (KeywordAction.acts mood),
    KeywordAction.rigged,
    KeywordAction.kept mood
  ]
    <> (Monad.guard (mood /= Mood.Had) *> [Grammar.only Library.owners])
    <> (Monad.guard (mood == Mood.Had) *> [Combat.compelled, Grammar.only (Combat.diverted mood), Grammar.only (Restricting.unimpeded True)])
    <> (Monad.guard (mood == Mood.Stated) *> [Changing.shielded quotation])
    <> [ Changing.change quotation mood,
         Perpetual.change quotation mood,
         Grammar.only Perpetual.intensifies,
         Changing.crowned quotation mood,
         -- "It assigns no combat damage this turn and you put a cube counter on ~".
         Scope.rarely (if mood == Mood.Stated then Grammar.before "you " (Grammar.ahead "put " (Picking.picked Counters.counters)) else Grammar.choice []),
         -- "You return that card to the battlefield."
         if mood == Mood.Stated then Grammar.choice (fmap yours ["put ", "return "]) else Grammar.choice [],
         Changing.altered quotation mood,
         Grammar.only (Copying.becoming quotation mood),
         players mood
       ]

-- | "You return that card to the battlefield", written only of a text that says so:
-- for every text it would double the wordings of what is moved.
yours :: String -> Grammar [Effect]
yours verb =
  let g = Grammar.before "you " (Grammar.ahead verb (Grammar.only moved))
      said s = Foldable.any (Text.isInfixOf (Text.pack ("you " <> verb))) (Scope.wanted s)
   in g {Grammar.render = \s es -> Monad.guard (said s) *> Grammar.render g s es}

-- | What is moved.
moved :: Grammar Effect
moved = Doing.kept (Move.exiling (Return.garbed (Grammar.choice [Move.move, Return.move Pile.Told])))

-- | What you are told to do: "destroy target creature".
commands :: Mood.Mood -> [Grammar [Effect]]
commands mood =
  [ Grammar.only Doubling.doubling,
    Grammar.only Doubling.exchange,
    Copying.duplicatePicked,
    Grammar.only Copying.duplicateRandom,
    Doing.parting (Picking.picked (Doing.kept . Picking.counting . Perpetual.handed [Zone.Exile] . Move.exiling . Perpetual.handed [Zone.Hand, Zone.Battlefield] $ Return.garbed (Grammar.choice [Move.move, Return.move (if mood == Mood.Offered then Pile.Offered else Pile.Told)]))),
    Grammar.only (Doing.kept (Grammar.choice [Apiece.hued, Apiece.typed])),
    Picking.picked (Picking.counting Status.status),
    Grammar.only Melding.exiling,
    Grammar.only Melding.melding,
    Doing.housed (Grammar.only (Return.garbed Conjuring.placed)),
    Conjuring.sifts,
    Conjuring.split,
    Conjuring.incubates,
    Conjuring.samples,
    Grammar.only Perpetual.chosen,
    Grammar.only Perpetual.chosenBuried,
    Grammar.only Perpetual.chosenEither,
    Grammar.only Perpetual.chosenSeveral,
    Grammar.only Picking.chosen,
    Grammar.only Attaching.attaching,
    Grammar.only Attaching.unattaching,
    Grammar.only KeywordAction.stack,
    Grammar.only KeywordAction.swept,
    KeywordAction.silencing (instruction Mood.Stated),
    Grammar.only Retargeting.changing,
    Grammar.only Rewording.rewording,
    Grammar.only Combat.removed,
    Grammar.only KeywordAction.special,
    Grammar.only KeywordAction.again,
    Grammar.only (Copying.spell quotation Reference.you),
    Copying.whichever,
    Grammar.only Offer.copying,
    Grammar.only Offer.elected,
    Offer.raided,
    Picking.picked Counters.counters,
    Grammar.only Counters.distributed,
    Counters.uncounted,
    Grammar.only (Counters.numbered Counters.clearing),
    Grammar.only (Counters.numbered Counters.sundry),
    Grammar.only Counters.moving,
    Grammar.only Counters.inheriting,
    Counters.exiled,
    Counters.capped,
    Counters.kindred,
    Lending.lending quotation,
    Grammar.only Control.exchanged,
    Control.restored,
    Grammar.only Changing.switched,
    Grammar.only Pile.look,
    Grammar.only Library.returned,
    Library.joined,
    Grammar.only Return.divided,
    Grammar.only (Hand.choose (mood == Mood.Offered)),
    Grammar.only (if mood == Mood.Offered then Grammar.choice [] else Hand.elected),
    Grammar.only Hand.plucked,
    Grammar.only Hand.singled,
    Grammar.only (Scope.rarely Offer.wholesale),
    Grammar.only Choosing.choose,
    Grammar.only Choosing.letter,
    Grammar.only Choosing.randomly,
    Grammar.only (Chance.taken Count.amount),
    Hand.purge,
    Grammar.only Hand.weed,
    Conjuring.fetches,
    Conjuring.unveils,
    Conjuring.stocks,
    Conjuring.crests,
    Casting.readied,
    Grammar.only Choosing.mana,
    Mana.mana,
    Grammar.only Mana.hued,
    KeywordAction.repeated,
    KeywordAction.assembled,
    Conjuring.heists,
    Grammar.only severally,
    Grammar.only Conjuring.conjuresBoth,
    Grammar.only Conjuring.strews,
    Grammar.only Conjuring.tiers,
    Prevention.prevention rider
  ]

-- | "For each of them, create a token that's a copy of it", "conjure a duplicate
-- of it", of what one event befell several of: one instruction makes them all.
severally :: Grammar Effect
severally =
  let words_ = Text.pack "for each of them, "
      slot = Target.becameSlot
      many s = Scope.much s == Just (Quantity.BoundCount slot)
      one s = s {Scope.antecedent = [slot], Scope.gathered = Nothing, Scope.plural = False}
      ofEach e = case e of
        Effect.CreateCopy c -> CreateCopy.original c == CopyOriginal.OfObject (ObjectRef.InSlot slot)
        Effect.Conjure c -> Conjure.cards c == ConjureCards.Duplicate (ObjectRef.InSlot slot)
        _ -> False
      g = Grammar.admitting (const ofEach) (Grammar.choice [Grammar.before "create " (Copying.duplicate quotation Reference.you), Conjuring.conjures (\base _ -> base <> " ") Reference.you])
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting [Text.unpack words_],
          Grammar.parse = \s t -> Monad.guard (many s) *> foldMap (Grammar.parse g (one s)) (Text.stripPrefix words_ t),
          Grammar.render = \s e -> Monad.guard (many s) *> fmap (Bifunctor.first (words_ <>)) (Grammar.render g (one s) e)
        }

-- | How instructions are said in place of an event.
instructing :: Replacement.Saying
instructing = Replacement.MkSaying {Replacement.instruction = instruction Mood.Stated, Replacement.rider = rider}

-- | What else happens as damage is prevented (CR 615.5), of "the damage
-- prevented this way": what prevents it is said first.
rider :: Grammar (RiderObligation.RiderObligation, [Effect])
rider =
  let prevented = Quantity.InSlot Target.thatMuchSlot
      plainly = Replacement.obliged . Grammar.before ". "
      life :: Grammar [Effect]
      life = Grammar.exactly "you gain life equal to the damage prevented this way" [Effect.GainLife (PlayerQuantity.MkPlayerQuantity Reference.you prevented)]
      -- "For each 1 damage prevented this way, create a token".
      each = Grammar.partial (traverse (Sentence.scale prevented)) (traverse (Sentence.unscale prevented)) (instruction Mood.Stated)
      way = "for each 1 damage prevented this way"
      dealt_ = Replacement.amounting Target.thatMuchSlot (instruction Mood.Stated)
      offered = Grammar.partial (Just . (,) RiderObligation.Optional) (\(obligation, es) -> Monad.guard (obligation == RiderObligation.Optional) *> Just es) (Grammar.before ". if damage is prevented this way, you may have " (Replacement.amounting Target.thatMuchSlot (instruction Mood.Had)))
   in Grammar.choice [plainly life, plainly (Grammar.before (way <> ", ") each), plainly (Grammar.after each (" " <> way)), plainly (Grammar.before "if damage is prevented this way, " dealt_), offered]

-- | "If a creature is dealt damage this way, destroy it": to every one there is.
struck :: Grammar [Effect]
struck = Grammar.before "if " (harmed " is dealt damage this way, ")

-- | "If ~ is saddled and a creature was dealt damage this way, that creature
-- perpetually gains ...", likewise.
struckWhile :: Natural.Natural -> Grammar (Clause.Clause Card.Card Ability)
struckWhile place =
  Grammar.mentioning " was dealt damage this way, " $
    Conditional.governed (Grammar.before "if " (Grammar.after (Conditional.naming (Conditional.general place)) " and ")) (Sentence.mandatory (harmed " was dealt damage this way, "))

-- | "A creature", those words, and what is done to every such one.
harmed :: String -> Grammar [Effect]
harmed way =
  let one = ObjectRef.InSlot Replacement.damagedSlot
      every f = ObjectRef.EachMatching (Noun.conjunction (Filter.IsBound Replacement.damagedSlot : Noun.conjuncts f))
      turned from to e = Dealing.affecting e >>= \(r, with) -> Monad.guard (r == from) *> Just (with to)
      match es = do
        e <- Maybe.listToMaybe es
        (ObjectRef.EachMatching (Filter.And (Filter.IsBound slot : fs)), _) <- Dealing.affecting e
        Monad.guard (slot == Replacement.damagedSlot && not (Foldable.null fs))
        let f = Noun.conjunction fs
        fmap ((,) f) (traverse (turned (every f) one) es)
      it g = Grammar.MkGrammar {Grammar.opens = Grammar.opens g, Grammar.parse = Grammar.parse g . spoken, Grammar.render = Grammar.render g . spoken}
      spoken s = s {Scope.antecedent = [Replacement.damagedSlot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = False}
   in -- "That creature" after it is not whatever else was dealt damage.
      Reference.forgetting $ Grammar.partial (\(f, es) -> traverse (turned one (every f)) es) match (Grammar.both (Grammar.after (Syntax.Cost.articled Noun.Permanent) way) (it (instruction Mood.Stated)))

-- | "That player or that planeswalker's controller discards two cards": the
-- same of each, one of whom there is not.
eitherWay :: Mood.Person -> Grammar [Effect]
eitherWay person =
  let words_ = Text.pack "that player or that planeswalker's controller "
      ways slot = (Player.performed quotation person (PlayerRef.InSlot slot), Player.performed quotation person (PlayerRef.HolderOfBound Holder.Controller Hop.Itself slot))
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting [Text.unpack words_],
          Grammar.parse = \s t -> do
            slot <- foldMap pure (Scope.struck s)
            ((), s1, t1) <- Grammar.parse (Grammar.word (Text.unpack words_)) s t
            (es, after, rest) <- Grammar.parse (fst (ways slot)) s1 t1
            (fs, _, end) <- Grammar.parse (snd (ways slot)) s1 t1
            Monad.guard (rest == end)
            pure (es <> fs, after, rest),
          Grammar.render = \s es -> do
            slot <- foldMap pure (Scope.struck s)
            let (as, bs) = List.splitAt (div (Foldable.length es) 2) es
            Monad.guard (not (Foldable.null as) && Foldable.length as == Foldable.length bs)
            (t, after) <- Grammar.render (fst (ways slot)) s as
            (u, _) <- Grammar.render (snd (ways slot)) s bs
            Monad.guard (t == u) *> [(words_ <> t, after)]
        }

-- | "For each opponent, create a 1/1 white Human creature token that's tapped and
-- attacking that player" (CR 508.4).
assailing :: Grammar Effect
assailing =
  let holder = SlotName.MkSlotName (Text.pack "opponent")
      sent e = case e of
        Effect.Create c -> Foldable.elem (EntryRiders.attacking (Create.riders c)) (fmap Just [EntryAttack.ThatPlayer holder, EntryAttack.UnderPlayer holder])
        _ -> False
      created = Player.performed quotation Mood.Imperative Reference.you
      among s = s {Scope.person = Just holder, Scope.whom = Nothing}
      token = created {Grammar.parse = Grammar.parse created . among, Grammar.render = Grammar.render created . among}
   in Reference.forgetting . Grammar.mentioning "attacking" $
        Grammar.embed
          (Selecting.looping PlayerRelation.Opponent holder)
          (\e -> case e of Effect.ForEach f -> Just (Foldable.toList (ForEach.body f)); _ -> Nothing)
          (Grammar.before "for each opponent, " (Grammar.admitting (const (Foldable.all sent)) token))

-- | What one player does, one thing or several.
players :: Mood.Mood -> Grammar [Effect]
players mood =
  let person = if mood == Mood.Had then Mood.Bare else Mood.Third
      -- The player is read first and says who the rest is about.
      about = informed (\s -> Grammar.depending (Grammar.after (Grammar.choice [Reference.player, Doing.doers]) " ") (whoever s) (Player.performed quotation person))
      aboutThem = informed (\s -> Grammar.depending Reference.severally (whoever s) (Player.performed quotation Mood.Bare))
      -- An effect on a card that names nobody is by whose hand it is in.
      whoever s es = case take 1 (PhraseBook.doers es <> foldMap Player.actor es) of
        [] -> foldMap (pure . snd) (Scope.exposed s)
        whom -> whom <> foldMap (friendly s) whom
      -- A friend's hand is that of a player in a slot.
      friendly s p = case p of
        PlayerRef.InSlot slot | Scope.friends s == Just slot -> [PlayerRef.EachInSlot slot]
        _ -> []
      -- Only a wording asks what is known.
      informed g = (g Scope.empty) {Grammar.render = \s es -> Grammar.render (g s) s es}
   in Grammar.choice
        ( (if mood == Mood.Stated then [Player.performed quotation Mood.Imperative Reference.you, Grammar.before "you " (Player.performed quotation Mood.Second Reference.you)] else [])
            <> [about, aboutThem, eitherWay person]
            <> (Monad.guard (mood == Mood.Stated) *> [Control.deputed (Player.performed quotation Mood.Third), Grammar.only (Doing.shirkers (Player.performed quotation Mood.Third)), Grammar.only (Doing.kept Player.shed)])
        )

-- | The clauses of one sentence or two, the first of them at the place given.
data Unit = MkUnit
  { -- | How many clauses it is.
    size :: Int,
    -- | Whether it is nothing but instructions, two of which are one clause.
    bare :: Bool,
    -- | Whether its words end the ability, their own period included.
    closing :: Bool,
    -- | Whether it is a line of a table of results, which all to the end or the
    -- next line is part of (CR 706.3a).
    lined :: Bool,
    -- | Whether its last sentence is what is done "if you do", which the rest of
    -- its paragraph is part of (CR 608.2c).
    branched :: Bool,
    grammar :: Grammar [Clause.Clause Card.Card Ability]
  }

-- | So many clauses, which others may follow.
spanning :: Int -> Grammar [Clause.Clause Card.Card Ability] -> Unit
spanning n g = MkUnit {size = n, bare = False, closing = False, lined = False, branched = False, grammar = g}

-- | One instruction or more in one sentence.
sentence :: Grammar [Effect]
sentence =
  let waiting = Grammar.choice [told, optional, Conditional.trailing told]
      -- Its cost may have exiled the source, which these words don't know (Shifty
      -- Doppelganger).
      movesSource e = case e of
        Effect.MoveToZone m -> MoveToZone.ref m == ObjectRef.InSlot Target.selfSlot
        _ -> False
      -- What is known as the ability is created 'Conditional.foregone' asks then.
      contingency = Grammar.choice [Grammar.exactly "" Nothing, Grammar.partial (Just . Just) id (Grammar.before "if " (Grammar.after (Grammar.admitting (const (not . Condition.declared)) Condition.resolving) ", "))]
   in Reference.wanting . Grammar.distinct . Mana.lasting . Mana.earmarking . Counters.lacing . Counters.fitting . Counters.settling . Counters.begetting . Sentence.commanded . Choosing.demanded . Grammar.choice $
        [ Sentence.postponing . Grammar.choice $
            [ Dealing.redirecting (Sentence.defining together),
              recounted,
              Changing.retaining (Sentence.defining together),
              Sentence.overall together,
              Sentence.rounding together,
              Sentence.defining (Reference.apiece (instruction Mood.Stated))
            ],
          Grammar.only Sentence.rebounding,
          Sentence.foregoing together,
          Grammar.only (Doing.severally together),
          Grammar.only (Selecting.worded together),
          Grammar.only (Doing.pricedly (Payment.unless (instruction Mood.Stated))),
          Grammar.only (Grammar.ahead "choose " (Doing.singled together)),
          Grammar.only Doing.drawn,
          Grammar.only (Doing.apiece together),
          Grammar.only (Sentence.awaiting (Grammar.choice [Time.then_, Trigger.next_]) waiting),
          Grammar.only (Sentence.contingent Time.then_ Offer.unplayed (Sentence.alone (Offer.stranded waiting))),
          -- "Return that creature to its owner's hand. If you do, create a Treasure token",
          -- asked of the return then.
          Grammar.only (Grammar.mentioning ". if you do, " (Sentence.contingent Time.then_ (Grammar.exactly "" Nothing) (Conditional.done told (Grammar.admitting (const (not . Foldable.any movesSource . Clause.effects)) (Conditional.following 0 branching))))),
          -- "If that card is still exiled", asked then.
          Grammar.only (Sentence.contingent Time.then_ (Grammar.partial (Just . Just) id (Grammar.before "if " (Grammar.after PhraseBook.conditions ", "))) (Sentence.alone waiting)),
          Grammar.only (Lending.copied (Sentence.awaiting Trigger.next_ waiting)),
          -- "It" in a sentence after is of the event, and so a part of the ability.
          Grammar.only (Reference.forgetting (Sentence.contingent Trigger.watching contingency (Grammar.choice [Sentence.alone (Sentence.enduring sentence waiting), Grammar.mentioning ". if you do, " (Sentence.two optional (Conditional.following 0 branching))])))
        ]

-- | How 'together' words a number bound for two instructions with no X, the second
-- calling it "that many", which 'Sentence.defining' says nothing of.
recounted :: Grammar [Effect]
recounted = together {Grammar.parse = \_ t -> Attempt.at t [], Grammar.render = \s es -> Monad.guard (SharedAmount.paired es) *> Grammar.render together s es}

-- | Instructions said in one breath, each in a wording of its own.
together :: Grammar [Effect]
together =
  let chunks = Grammar.chunkedWhere (Reference.textHas Reference.sought) (reverse . Sentence.cuts) (Grammar.choice [Grammar.word " and ", Reference.apart ", then ", Scope.rarely (Reference.apart ", and "), Scope.rarely (Reference.apart ", ")]) (instruction Mood.Stated)
      -- "Each opponent loses 1 life, you gain 1 life, and you draw a card".
      enumerated = Grammar.partial (const Nothing) (\es -> Monad.guard (Foldable.length es == 3 && Foldable.and (zipWith Changing.separable es (drop 1 es))) *> Just (fmap pure es)) (Grammar.listed "and" (instruction Mood.Stated))
   in chunks {Grammar.render = \s es -> Grammar.render chunks s es <> Grammar.render enumerated s es}

sentences :: Grammar [Effect]
sentences =
  Grammar.distinct $
    Grammar.choice
      [ Sentence.inBreaths sentence (Grammar.chunkedWhere (Reference.textHas Reference.sought) Sentence.cuts (Grammar.choice (fmap Reference.apart [". ", ". then "])) sentence),
        Sentence.carrying together
      ]

-- | The sentences of a branch, whose pile's words go on for as long as they are
-- of it.
branching :: Grammar [Effect]
branching = Reference.noting (\_ s -> s {Scope.pile = fmap (\pile -> pile {Scope.contingent = True}) (Scope.pile s)}) sentences

-- | Instructions and nothing else.
plain :: Grammar (Clause.Clause Card.Card Ability)
plain = Pile.settled (Sentence.mandatory sentences)

-- | A sentence of instructions, and those after it that are a part of it. What is
-- chosen on a condition is chosen for the sentence after it.
told :: Grammar (Clause.Clause Card.Card Ability)
told =
  let alone es = Foldable.all (Maybe.isJust . Choosing.chosen) (es :: [Effect])
      chosenFor =
        Grammar.embed
          (\(e, es) -> Sentence.clause Optionality.Mandatory Nothing (e : es))
          (\c -> case Sentence.effects c of e : es@(_ : _) | alone [e] -> Just (e, es); _ -> Nothing)
          (Grammar.both (Grammar.after Choosing.choose ". ") sentence)
   in Grammar.choice
        [ Grammar.admitting (const (not . alone . Sentence.effects)) (Sentence.continued sentence (Sentence.mandatory sentence)),
          chosenFor
        ]

-- | "You may draw a card", which governs what is joined to it, not the next
-- sentence.
optional :: Grammar (Clause.Clause Card.Card Ability)
optional =
  let offered = Sentence.defining . Grammar.chunkedAt (reverse . Sentence.cuts) (Grammar.choice (fmap Grammar.word [" and ", ", then "]))
      offering =
        Grammar.embed (Sentence.clause Sentence.may Nothing) (Just . Sentence.effects) . Counters.fitting . Grammar.choice $
          [ Grammar.before "you may " (offered (instruction Mood.Offered)),
            Grammar.before "you may have " (offered (instruction Mood.Had))
          ]
   in Grammar.admitting (const (not . Sentence.recounting)) (Pile.continued (Sentence.continued sentence offering))

-- | "Its controller may search their library ...", "each opponent may ...", of
-- whom those who do are then the ones instructed.
permitted :: Grammar (Clause.Clause Card.Card Ability)
permitted =
  let -- What each of several may discard is asked of them all at once ('Player.shed').
      shed who es = case es of
        Effect.Discard (Discard.Counted _) : _ -> Doing.crowded who
        _ -> False
      granted who = case who of
        PlayerRef.InSlot _ -> Player.performed quotation Mood.Bare who
        PlayerRef.HolderOfBound {} -> Player.performed quotation Mood.Bare who
        _ -> Player.performed quotation Mood.Bare (PlayerRef.EachInSlot Target.mayersSlot)
      optionally who = Optionality.Optional who MayPass.AllSeatsFirst
      -- "May have ~ deal 1 damage to the second player".
      had = Grammar.ahead "have " (Grammar.before "have " (instruction Mood.Had))
   in Grammar.partial
        (\(who, es) -> Monad.guard (not (shed who es)) *> Just (Sentence.clause (optionally who) Nothing es))
        (\c -> case Clause.optionality c of Optionality.Optional who MayPass.AllSeatsFirst | who /= Reference.you, c == Sentence.clause (Clause.optionality c) Nothing (Sentence.effects c) -> Just (who, Sentence.effects c); _ -> Nothing)
        (Grammar.depending (Grammar.after (Grammar.choice [Reference.player, Doing.doers]) " may ") (\(who, _) -> [who]) (\who -> Grammar.partial (Just . (,) who) (\(p, es) -> Monad.guard (p == who) *> Just es) (Grammar.choice [granted who, Grammar.admitting (\s _ -> Maybe.isJust (Scope.ranked s)) had])))

-- | "You may discard a card. If you do, draw a card", where paying it is no cost
-- 'Payment.gated' reads.
accepted :: Natural.Natural -> Grammar [Clause.Clause Card.Card Ability]
accepted place =
  let whole = Sentence.two (Grammar.choice [optional, Counters.exacting]) (Conditional.following place branching)
      gated = Payment.gated branching
   in whole {Grammar.parse = \s t -> Monad.guard (Scope.lax s || Foldable.null (Attempt.readings (Grammar.parse gated s t))) *> Grammar.parse whole s t}

-- | 'Hand.together', which each player may take or leave.
shared :: Grammar (Clause.Clause Card.Card Ability)
shared = Grammar.embed (Sentence.clause (Optionality.Optional (PlayerRef.Relative PlayerRelation.AnyPlayer) MayPass.AllSeatsFirst) Nothing) (Just . Sentence.effects) Hand.together

-- | The clauses of one sentence or two, the first of them at the place given.
-- Each entry is a family of wordings, tried in this order.
units :: Natural.Natural -> [Unit]
units place =
  let following = Conditional.following place branching
      asking = Conditional.asking place
      -- What a sentence before looked at is not lent past these.
      settled = Reference.noting (\_ s -> s {Scope.lent = False})
      taking = Sentence.offered (Grammar.only Hand.option)
      -- "If you do" asks whether the copy was cast, which a clause that also
      -- exiled the card, or worked out a number for the offer, could not say, or
      -- whether the Aura was attached, which one that also sacrificed its host
      -- could not.
      casting c = case Sentence.effects c of
        Effect.BindAmount _ : rest | Foldable.any (\x -> case x of Effect.OfferCast _ -> True; _ -> False) rest -> True
        _ : rest@(_ : _) -> Foldable.any (\x -> case x of Effect.OfferCast o -> OfferCast.copied o; Effect.AttachTarget _ -> True; _ -> False) rest
        _ -> False
      unless = Payment.unless (Sentence.defining (Grammar.chunked (Grammar.word " and ") (instruction Mood.Stated)))
      sooner = Sentence.mandatory (Grammar.chunked (Grammar.word " and ") (instruction Mood.Stated))
   in [ (spanning 1 (Grammar.admitting (\s _ -> not (Scope.lent s)) (Grammar.only plain))) {bare = True},
        spanning 1 (settled (Grammar.only optional)),
        spanning 1 (settled (Grammar.only permitted)),
        spanning 1 (Grammar.only shared),
        spanning 2 (settled (Status.turning place)),
        spanning 2 (settled (Status.elected place 2)),
        spanning 3 (settled (Status.elected place 3)),
        spanning 2 (settled (Villainy.facing place together (instruction Mood.Offered))),
        spanning 4 (settled (Status.elected place 4)),
        spanning 5 (settled (Status.elected place 5)),
        (spanning 2 (accepted place)) {branched = True},
        (spanning 2 (settled (Sentence.two optional (Conditional.offering place optional)))) {branched = True},
        spanning 2 . settled . Grammar.choice $
          [ Copying.retargeted (Conditional.instead False sentence),
            Conditional.instead False sentence,
            Conditional.insteadLaden False sentence,
            Conditional.insteadPriced False unless sentence,
            Conditional.otherwise_ False place sentence,
            Conditional.otherwiseOffered False place sentence optional
          ],
        spanning 3 . settled . Grammar.choice $
          [ Copying.retargeted (Conditional.instead True sentence),
            Conditional.instead True sentence,
            Conditional.insteadLaden True sentence,
            Conditional.insteadPriced True unless sentence,
            Conditional.otherwise_ True place sentence,
            Conditional.otherwiseOffered True place sentence optional
          ],
        spanning 2 (settled (Conditional.echoed plain)),
        spanning 2 (settled (Conditional.parting (Grammar.choice [told, optional]))),
        spanning 1 . settled . Grammar.only . Grammar.choice $
          [ asking told,
            struckWhile place,
            asking optional,
            Conditional.merged (Grammar.choice [asking optional, optional]) following,
            Conditional.merged (Grammar.admitting (const (Foldable.all (Maybe.isJust . Choosing.chosen) . Clause.effects)) optional) following,
            -- What else is said of a card there is only then.
            Reference.laxly (asking (Grammar.admitting (const ((> 1) . Foldable.length . Clause.effects)) plain)),
            Offer.provided
          ],
        spanning 1 . settled . Grammar.only . Grammar.choice $
          [ Grammar.mentioning " if " (Grammar.choice [Conditional.trailing (Sentence.present told), Conditional.trailing optional]),
            Conditional.excused (Sentence.present told)
          ],
        spanning 1 (settled (Copying.retargeted (Grammar.only (Grammar.choice [Conditional.trailing (Sentence.present told), Copying.unfinished told])))),
        -- "Counter that spell if it has the same mana value as the revealed card".
        (spanning 2 (settled (Grammar.mentioning ". if you do, " (Grammar.mentioning " if it has " (Sentence.two optional (Conditional.offering place (Conditional.trailing (Sentence.present told)))))))) {branched = True},
        spanning 2 (settled (Conditional.excusedLast sooner (Sentence.present told))),
        (spanning 2 (settled (Conditional.done (Grammar.admitting (const (not . casting)) told) (Grammar.choice [following, Conditional.offering place optional])))) {branched = True},
        spanning 1 . settled . Grammar.only . Grammar.choice $
          [ Payment.compelled sentences,
            Payment.spurned sentences,
            Payment.unable sentences
          ],
        spanning 2 (settled (Payment.either_ place sentence)),
        spanning 2 (settled (Payment.conceded place unless sentence)),
        spanning 2 (settled (Conditional.failing place told sentence)),
        spanning 2 (settled (Conditional.reverting place)),
        spanning 1 (settled (Grammar.only Paying.freely)),
        (spanning 2 (settled (Paying.gated sentence))) {branched = True},
        (spanning 2 (Paying.prompting modal)) {closing = True},
        (spanning 2 (settled (Sentence.two (asking optional) following))) {branched = True},
        -- "You may shuffle it into its owner's library if it's in your graveyard. If you
        -- do, investigate".
        (spanning 2 (settled (Grammar.mentioning ". if you do, " (Sentence.two (Grammar.mentioning " if " (Conditional.trailing optional)) following)))) {branched = True},
        spanning 2 (settled (Offer.spurned place optional sentences)),
        (spanning 3 (settled (Offer.rewarded place told branching))) {branched = True},
        spanning 2 (settled (Offer.welcomed place sentences)),
        spanning 2 (settled Offer.dearer),
        spanning 3 (settled (Offer.outbid reckoning place optional sentences)),
        (spanning 1 (settled (Grammar.only (Conditional.lining (Grammar.choice [plain, optional]))))) {lined = True},
        (spanning 2 (settled (Conditional.liningBoth (Sentence.two optional (Grammar.choice [following, Grammar.before ". " plain]))))) {lined = True},
        (spanning 2 (Sentence.two taking following)) {branched = True},
        -- "You may choose a card from it. If you do, ... If you don't, ..."
        spanning 3 (Grammar.embed (uncurry (:)) List.uncons (Grammar.both taking (Sentence.two following (Conditional.refusing place (Grammar.before ". if you don't, " sentences))))),
        -- "You may choose a card in your hand. If you do, ... Otherwise, ..."
        spanning 3 (Grammar.mentioning " otherwise, " (Grammar.embed (uncurry (:)) List.uncons (Grammar.both (Grammar.admitting (const (Foldable.all Perpetual.isChoice . Clause.effects)) optional) (Sentence.two following (Conditional.refusing place (Grammar.before ". otherwise, " sentences)))))),
        (spanning 1 (Grammar.only (Payment.gated branching))) {branched = True},
        (spanning 1 . Grammar.only . Grammar.choice $ [Prompting.reflexive modal, Prompting.compelled modal, Prompting.prompted sentence modal, Prompting.accepted optional modal, Prompting.coerced sentence modal, Prompting.connived sentence modal, Prompting.spent sentence modal]) {closing = True},
        (spanning 2 (Prompting.vanished modal)) {closing = True},
        (spanning 2 (Prompting.foraged place modal)) {closing = True},
        (spanning 1 (Grammar.only (Conditional.prompting modal))) {closing = True},
        spanning 1 (Grammar.only (Grammar.mentioning ", if " (Conditional.foregone Trigger.watching told))),
        spanning 2 (Conditional.exhumed sentence),
        spanning 3 Choosing.kindly,
        spanning 1 (Grammar.only (Conditional.repeating sentence)),
        spanning 1 (Conditional.unregenerated (Grammar.only (Grammar.choice [told, Conditional.trailing told, unless]))),
        spanning 2 (Conditional.unregenerated (Grammar.choice [Conditional.instead False sentence, Conditional.dared place sentence])),
        spanning 2 (settled (Conditional.averted place sentence)),
        spanning 4 (settled (Conditional.requited place (instruction Mood.Offered) sentence)),
        spanning 2 (settled (Conditional.dared place sentence)),
        spanning 2 Payment.ransomed,
        spanning 1 (Grammar.only (Doing.regrown (Searching.searched Mood.Bare (PlayerRef.EachInSlot Target.mayersSlot)))),
        spanning 3 (Conditional.unregenerated (Conditional.instead True sentence)),
        spanning 1 (Grammar.only (Payment.redeemed sentence)),
        spanning 3 (Grammar.partial (Just . fmap (Sentence.clause Optionality.Mandatory Nothing . pure)) (traverse (\c -> case Sentence.effects c of [e] | c == Sentence.clause Optionality.Mandatory Nothing [e] -> Just e; _ -> Nothing)) Return.renewed),
        spanning 1 (Grammar.only Payment.enduring),
        spanning 2 (Sentence.two (Sentence.mandatory (instruction Mood.Stated)) (Grammar.before " and " Payment.enduring)),
        spanning 2 (Sentence.two Payment.offered (Conditional.offering place Payment.enduring)),
        spanning 1 (Grammar.only (Grammar.choice [unless, Payment.apiece unless, KeywordAction.diverting unless])),
        -- CR 603.5.
        spanning 1 (Grammar.only (Grammar.partial (\c -> Just c {Clause.optionality = Sentence.may}) (\c -> Monad.guard (Clause.optionality c == Sentence.may) *> Just c {Clause.optionality = Optionality.Mandatory}) (Grammar.before "you may " unless))),
        spanning 2 (Payment.priceLast sooner unless),
        spanning 2 (Payment.sparing place unless sentence),
        spanning 1 (Grammar.only (Payment.answered sentences)),
        spanning 1 (Grammar.only (Payment.invited sentences)),
        spanning 1 (Grammar.only (Payment.unpaid sentence)),
        spanning 1 (Grammar.only Counters.monstrosity),
        spanning 3 (settled (Conditional.tiered False (Grammar.choice [told, optional]))),
        spanning 4 (settled (Conditional.tiered True (Grammar.choice [told, optional])))
      ]
        <> fmap (\n -> spanning n (settled (PhraseBook.passages n))) PhraseBook.sizes

-- | A mode's clauses and the period closing them (CR 608.2c).
clauses :: Grammar [Clause.Clause Card.Card Ability]
clauses =
  let from place after line = Maybe.fromMaybe (Grammar.choice []) $ do
        next_ <- Maybe.listToMaybe (List.genericDrop place places)
        lookup (maybe False (\b -> bare b || branched b) after, maybe False lined after, line) next_
      -- What may stand at each place, by what 'from' asks of the unit before it.
      -- Shared, since the tree of every unit after every other has no end.
      places = fmap at [0 ..]
      at place =
        let each = fmap (\u -> (u, unit place u)) (units place)
            bools = [False, True]
         in do
              joined <- bools
              tabled <- bools
              line <- bools
              pure ((joined, tabled, line), Grammar.choice (fmap snd (filter (\(u, _) -> not (joined && bare u) && lined u == line && (line || not tabled)) each)))
      -- What one clause may or may not have done, no other may speak of.
      sealed u = Reference.seeking (if bare u then grammar u else Sentence.sealing (grammar u))
      -- An "if" and its opposite are one question, which 'Conditional.otherwise_'
      -- asks.
      parted cs ds = maybe False (\(_, c) -> Foldable.any (Conditional.contradicting c) (take 1 ds)) (List.unsnoc cs)
      unit place u =
        Grammar.distinct $
          if closing u
            then sealed u
            else
              Grammar.partial
                (\(cs, ds) -> Monad.guard (not (parted cs ds)) *> Just (cs <> ds))
                (\cs -> Monad.guard (Foldable.length cs >= size u) *> Monad.mfilter (not . uncurry parted) (Just (splitAt (size u) cs)))
                (Grammar.choice [Grammar.sharing (sealed u) (more (place + Int.toNaturalSaturating (size u)) u), exclaimed (sealed u)])
      more place u =
        Grammar.choice
          [ Grammar.exactly "." [],
            next (Grammar.choice (fmap Reference.apart [". ", ". then "])) (from place (Just u) False),
            -- "Each player may draw a card, then each player who drew a card this way".
            Scope.rarely (next (Reference.apart ", then ") (Grammar.ahead "each player who " (from place (Just u) False))),
            -- What is done "if you do" ends with its paragraph.
            if branched u then next (Reference.apart ".\n") (from place (Just u {branched = False}) False) else Grammar.choice [],
            -- A line of a table is printed as one.
            next (Grammar.choice [Reference.apart ".\n", Scope.rarely (Reference.apart ". ")]) (from place (Just u) True),
            -- "Scry 3, then you may reveal the top card of your library".
            if bare u
              then next (Reference.apart ", then ") (Grammar.admitting (const (Foldable.any Sentence.voluntary . take 1)) (from place (Just u) False))
              else Scope.rarely (next (Reference.apart ", then ") (Grammar.ahead "you may " (from place (Just u) False)))
          ]
      next joint rest = Grammar.partial (Just . snd) (\cs -> Monad.guard (not (Foldable.null cs)) *> Just ((), cs)) (Grammar.both joint rest)
      -- "Seek a card with start your engines!", ended by the keyword's own mark.
      exclaimed :: Grammar [Clause.Clause Card.Card Ability] -> Grammar ([Clause.Clause Card.Card Ability], [Clause.Clause Card.Card Ability])
      exclaimed g =
        let mark = Text.pack "!"
            ended t rest = Text.isSuffixOf mark (Text.dropEnd (Text.length rest) t)
         in Grammar.MkGrammar
              { Grammar.opens = Grammar.opens g,
                Grammar.parse = \s t -> Monad.guard (Text.isInfixOf mark t) *> fmap (\(cs, after, rest) -> ((cs, []), after, rest)) (Monad.mfilter (\(_, _, rest) -> ended t rest) (Grammar.parse g s t)),
                Grammar.render = \s (cs, ds) -> Monad.guard (Foldable.null ds && Foldable.any (Text.isInfixOf mark) (Scope.wanted s)) *> filter (Text.isSuffixOf mark . fst) (Grammar.render g s cs)
              }
   in Dealing.shielding (Dealing.harming (from 0 Nothing False))

-- | A payload (CR 700.2): instructions, or a choice among modes.
modal :: Grammar (Modal.Modal Card.Card Ability)
modal =
  let one = Grammar.partial (Just . Sentence.payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory . pure) (\m -> case Foldable.toList (Modal.modes m) of [x] | m == Sentence.payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory [x] -> Just x; _ -> Nothing) mode
   in Grammar.choice [one, chosen]

-- | A mode, whose target slots are the ones its words announce, from first word
-- to the period ending it, or the name of a card with none.
mode :: Grammar (Mode.Mode Card.Card Ability)
mode =
  let -- "The exiled card" of 'Offer.casting' is what another ability exiled (CR
      -- 607.2a), so not where this one exiles something; 'Offer.copying' tells the
      -- two apart itself, and "a creature spell from among cards exiled with ~" is
      -- any of them.
      linked e = case e of
        Effect.OfferCast o | Just (ObjectRef.EachCardInExiledPile _) <- OfferCast.ref o -> not (OfferCast.copied o) && Maybe.isNothing (CastOffer.restriction (OfferCast.offer o))
        Effect.ArmDelayedTrigger _ -> Foldable.any (Foldable.any (Foldable.any linked . Mode.allEffects) . Modal.modes) (fmap (\(_, _, m) -> m) (Reflexive.deferred e))
        _ -> False
      exiles e = case e of
        Effect.MoveToZone m -> MoveToZone.zone m == Zone.Exile
        _ -> False
      -- "Exile up to one target Equipment attached to that creature" does not
      -- where that creature is an illegal target (Fiery Annihilation's ruling),
      -- which is not what is read of the Equipment alone.
      attached m f = case f of
        Filter.IsAttachedTo (Anchor.Bound Nothing slot) -> Map.member slot (Mode.targetSlots m)
        _ -> False
      sound m =
        not (Foldable.any linked (Mode.allEffects m) && Foldable.any exiles (Mode.allEffects m))
          && not (Foldable.any (Foldable.any (attached m) . foldMap Noun.conjuncts . TargetSlot.filter) (Mode.targetSlots m))
      either_ = Grammar.choice [clauses, Sentence.choosing clauses]
      -- What a line of a table is done to is best chosen before the roll.
      worded = either_ {Grammar.render = \s cs -> Grammar.render (if Sentence.rolling cs then Grammar.choice [Sentence.choosing clauses, clauses] else either_) s cs}
   in Grammar.rather (Grammar.admitting (const sound) (Sentence.moded worded)) PhraseBook.titles

-- | What an activated ability does, whose "add {G} or {W}" is a mode for each.
activated :: Grammar (Modal.Modal Card.Card Ability)
activated =
  let either_ = Grammar.choice [ofMana, modal]
   in either_ {Grammar.render = \s m -> let ofOne = Grammar.render ofMana s m in if Foldable.null ofOne then Grammar.render modal s m else ofOne}

-- | "Add {G} or {W}. ~ deals 1 damage to you.": a mode for each kind of mana,
-- alike in all else.
ofMana :: Grammar (Modal.Modal Card.Card Ability)
ofMana =
  let whole = Sentence.payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory
      -- The "or" of an ability this one grants is that one's.
      unquoted t = Text.concat (fmap snd (filter fst (zip (cycle [True, False]) (Text.splitOn (Text.pack "\"") t))))
      parsing s t = do
        Monad.guard (Scope.modes s && Foldable.any (\w -> Text.isInfixOf (Text.pack w) (unquoted t)) ["} or {", "}, or {", "} or x {", "} or one mana of the chosen color"])
        n <- Attempt.each [2 .. 5]
        let reading i = Grammar.parse mode s {Scope.picked = Just (i, n)} t
        (first, after, rest) <- reading 0
        others <- traverse (Attempt.among (take 1 . Foldable.concatMap (\(m, _, end) -> Monad.guard (end == rest) *> [m])) . reading) [1 .. n - 1]
        pure (whole (first : others), after {Scope.picked = Nothing}, rest)
      kinds m = foldMap (takeWhile (not . Foldable.null) . fmap symbolOf . Foldable.toList . Clause.effects) (take 1 (Foldable.toList (Mode.clauses m)))
      symbolOf e = case e of
        Effect.AddMana a | offerable (ManaAddition.production a) -> [ManaAddition.production a]
        _ -> []
      offerable p = case p of
        ManaProduction.OfType _ -> True
        _ -> p == ManaProduction.Chosen
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = parsing,
          Grammar.render = \s m -> do
            let modes = Foldable.toList (Modal.modes m)
            Monad.guard (Foldable.length modes > 1 && m == whole modes)
            (t, after) <- foldMap (Grammar.render mode s {Scope.offered = fmap (Foldable.concat . kinds) modes}) (take 1 modes)
            -- Only the first mode is written, so the rest must be read out of it.
            Monad.guard (Foldable.any (\(read_, _, rest) -> read_ == m && Text.null rest) (Attempt.readings (parsing s (Text.toLower t))))
            pure (t, after {Scope.offered = []})
        }

-- | How many modes to choose instead of one.
data More
  = Both
  | EitherOrBoth
  | UpToTwo
  | OneOrMore
  | AnyNumber
  deriving (Eq, Ord, Show)

mores :: [(Text.Text, More)]
mores =
  [ (Text.pack "you may choose both", EitherOrBoth),
    (Text.pack "choose both", Both),
    (Text.pack "you may choose two", UpToTwo),
    (Text.pack "choose one or more", OneOrMore),
    (Text.pack "choose any number", AnyNumber)
  ]

-- | That choice of so many modes, "both" being of two.
widened :: More -> Natural.Natural -> Maybe ModeSelection.ModeSelection
widened more n =
  let between least most = Just (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween least most))
   in case more of
        Both -> Monad.guard (n == 2) *> Just (ModeSelection.ChooseExactly 2)
        EitherOrBoth -> Monad.guard (n == 2) *> between 1 2
        UpToTwo -> Monad.guard (n > 2) *> between 1 2
        OneOrMore -> Monad.guard (n > 2) *> between 1 n
        -- CR 107.1c.
        AnyNumber -> Monad.guard (n > 2) *> between 0 n

-- | "Choose one --" and the modes, each after its bullet (CR 700.2).
chosen :: Grammar (Modal.Modal Card.Card Ability)
chosen =
  let dash t = Text.pack (t <> " \8212 ")
      -- CR 700.2d.
      repeating t = Text.pack (t <> ". you may choose the same mode more than once. ")
      exactly n = const (Just (ModeSelection.ChooseExactly n))
      between n = Just (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 n))
      headers =
        [ (dash "choose one", ModeMemory.NoMemory, exactly 1),
          (dash "choose up to one", ModeMemory.NoMemory, const (Just (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 0 1)))),
          (dash "choose two", ModeMemory.NoMemory, exactly 2),
          (dash "choose three", ModeMemory.NoMemory, exactly 3),
          (repeating "choose two", ModeMemory.NoMemory, const (Just (ModeSelection.ChooseExactlyWithRepeats (Quantity.Literal 2)))),
          (repeating "choose three", ModeMemory.NoMemory, const (Just (ModeSelection.ChooseExactlyWithRepeats (Quantity.Literal 3)))),
          (dash "choose one or both", ModeMemory.NoMemory, \n -> if n == 2 then between 2 else Nothing),
          (dash "choose one or more", ModeMemory.NoMemory, \n -> if n > 2 then between n else Nothing),
          -- CR 107.1c.
          (dash "choose any number", ModeMemory.NoMemory, \n -> if n > 2 then Just (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 0 n)) else Nothing),
          (dash "choose one that hasn't been chosen", ModeMemory.ObjectLifetime, exactly 1),
          (dash "choose one that hasn't been chosen this turn", ModeMemory.ThisTurn, exactly 1),
          (dash "choose one that wasn't chosen during your last combat", ModeMemory.YourLastCombat, exactly 1),
          (Text.pack "choose one that hasn't been chosen this turn. ", ModeMemory.ThisTurn, exactly 1),
          (Text.pack "choose one. ", ModeMemory.NoMemory, exactly 1)
        ]
      -- "Choose one. If ~ was kicked, choose both instead." (CR 700.2), which
      -- number is asked as the spell is cast.
      changing :: Grammar (Condition.Type.Condition, More)
      changing =
        let commanding = Grammar.exactly "you control a commander" (Comparing.least 1 (Quantity.Count (Count.members Zone.Battlefield Count.anyone (Filter.And [Filter.IsCommander, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))))
            -- A spell's modes are chosen as it is cast, said or not (CR 601.2b).
            asked = Grammar.choice [commanding, Condition.resolving]
            asked_ = Grammar.choice [asked, Grammar.admitting (\s _ -> not (Scope.permanent s)) (Scope.rarely (Grammar.closed asked (" as you cast " <> Reference.self)))]
         in Grammar.before "choose one. if " (Grammar.both (Grammar.after asked_ ", ") (Grammar.after (Grammar.spelled mores) " instead. "))
      instead_ c more = ModeSelection.ChooseInstead ChooseInstead.MkChooseInstead {ChooseInstead.condition = Just c, ChooseInstead.ordinary = ModeSelection.ChooseExactly 1, ChooseInstead.instead = more}
      -- What the header says of so many modes.
      changed (c, more) = fmap (instead_ c) . widened more
      changings m n = case Modal.selection m of
        ModeSelection.ChooseInstead x | Just c <- ChooseInstead.condition x -> fmap ((,) c) (filter (\more -> widened more n == Just (ChooseInstead.instead x)) (fmap snd mores))
        _ -> []
      items = itemised "\8226 " mode
      -- What is done whichever is chosen (CR 608.2c), of no target.
      common = Grammar.before "\n" (Grammar.partial (\x -> Monad.guard (Map.null (Mode.targetSlots x)) *> Just (Foldable.toList (Mode.clauses x))) (\cs -> Just Mode.MkMode {Mode.clauses = Seq.fromList cs, Mode.targetSlots = Map.empty}) mode)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.anything,
          Grammar.parse = \s t -> do
            (memory, select, rest) <-
              ( do
                  (header, memory, select) <- Attempt.each headers
                  rest <- Attempt.strip header t
                  pure (memory, select, rest)
              )
                <> fmap (\(more, _, rest) -> (ModeMemory.NoMemory, changed more, rest)) (Grammar.parse changing s t)
            (modes, after, end) <- Grammar.parse items s rest
            selection <- foldMap pure (select (List.genericLength modes))
            let m = Sentence.payload selection memory modes
                said = Text.take (Text.length rest - Text.length end) rest
            -- A spell's paragraph after its modes is no part of the last one.
            Monad.guard (Scope.permanent s || not (Text.isInfixOf (Text.pack "\n") said))
            pure (m, after, end) <> do
              Monad.guard (not (Scope.permanent s))
              (cs, after1, end1) <- Grammar.parse common s {Scope.supply = Scope.supply after} end
              pure (m {Modal.shared = Seq.fromList cs}, after1, end1),
          Grammar.render = \s whole -> do
            let modes = Foldable.toList (Modal.modes whole)
                m = whole {Modal.shared = Seq.empty}
                cs = Foldable.toList (Modal.shared whole)
                -- Worded once, whatever the header.
                itemized = Grammar.render items s modes
            (header, memory, select) <- headers <> Foldable.concatMap (\more -> fmap (\(header, _) -> (header, ModeMemory.NoMemory, changed more)) (Grammar.render changing s more)) (changings m (List.genericLength modes))
            selection <- foldMap pure (select (List.genericLength modes))
            Monad.guard (Foldable.length modes > 1 && m == Sentence.payload selection memory modes)
            (t, after) <- fmap (Bifunctor.first (header <>)) itemized
            if Foldable.null cs then [(t, after)] else fmap (Bifunctor.first (t <>)) (Grammar.render common s cs)
        }

-- | "An opponent chooses one \8212", of whom "that player" is said in the modes
-- (CR 700.2e).
conceded :: Grammar (Modal.Modal Card.Card Ability)
conceded =
  let whole = Sentence.payload (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory
      known = Reference.supposing (\s -> s {Scope.person = Just (SlotName.MkSlotName (Text.pack "modeChooser"))})
   in Grammar.embed whole (Just . Foldable.toList . Modal.modes) (Grammar.before "an opponent chooses one \8212 " (Grammar.admitting (const ((> 1) . Foldable.length)) (known (itemised "\8226 " mode))))

-- | The modes of a spell with spree or tiered, each after its own cost (CR
-- 700.2h): "+ {1} \8212 Destroy target artifact."
priced :: Grammar ([Cost.Type.Cost Keyword.Keyword], Modal.Modal Card.Card Ability)
priced =
  let costed = Grammar.both (Grammar.after Syntax.Cost.cost " \8212 ") mode
      choosing :: (Natural.Natural -> ModeSelection.ModeSelection) -> String -> Grammar ([Cost.Type.Cost Keyword.Keyword], Modal.Modal Card.Card Ability)
      choosing select bullet =
        Grammar.embed
          (\items -> (fmap fst items, Sentence.payload (select (List.genericLength items)) ModeMemory.NoMemory (fmap snd items)))
          (\(costs, m) -> Monad.guard (Foldable.length costs == Foldable.length (Modal.modes m)) *> Just (zip costs (Foldable.toList (Modal.modes m))))
          (Grammar.admitting (const (not . Foldable.null . drop 1)) (itemised bullet costed))
   in Grammar.choice
        [ -- CR 702.172a.
          choosing (ModeSelection.ChooseBetween . ChooseBetween.MkChooseBetween 1) "+ ",
          -- CR 702.183a.
          choosing (const (ModeSelection.ChooseExactly 1)) "\8226 "
        ]

-- | Each of several after its bullet, all said of what was named before the first.
itemised :: String -> Grammar a -> Grammar [a]
itemised literal g =
  let bullet = Text.pack literal
      among s =
        let restored after = s {Scope.supply = Scope.supply after}
         in \t -> do
              rest <- Attempt.strip bullet t
              (m, after, end) <- Grammar.parse g s rest
              case Text.stripPrefix (Text.pack " ") end of
                Just next | Text.isPrefixOf bullet next -> fmap (\(ms, final, last_) -> (m : ms, final, last_)) (among (restored after) next)
                _ -> pure ([m], restored after, end)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.verbatim literal,
          Grammar.parse = among,
          Grammar.render = \s items -> do
            -- Some wordings of each, the shortest, fewer the more there are to
            -- combine.
            let few :: Int
                few = case Foldable.length items of
                  2 -> 24
                  3 -> 8
                  4 -> 6
                  _ -> 1
                some ts = take few (List.sortOn Text.length (ListUtils.nubOrd ts))
                -- The one the text wanted has, if any, for which the rest need not
                -- be worked out.
                said ts = case Scope.wanted s >>= \text -> Foldable.find (itemIn text) ts of
                  Just t -> [t]
                  Nothing -> some ts
                itemIn text t = let item = Text.toLower (bullet <> t) in Text.isSuffixOf item text || Foldable.any (\end -> Text.isInfixOf (item <> end) text) [Text.pack " " <> bullet, Text.pack "\n"]
            ts <- traverse (said . take 1024 . fmap fst . Grammar.render g s) items
            pure (Text.unwords (fmap (bullet <>) ts), s)
        }
