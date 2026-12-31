{-# LANGUAGE Safe #-}

-- Who controls objects, changed by an instruction (CR 613.1b).
module Parun.Oracle.Syntax.Control where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ChoosePlayer as ChoosePlayer
import qualified Parun.Types.ControlSides as ControlSides
import qualified Parun.Types.ControlSlots as ControlSlots
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | "An opponent draws a card", one you choose (CR 608.2d), given what a player
-- does.
deputed :: (PlayerRef.PlayerRef -> Grammar [Effect]) -> Grammar [Effect]
deputed doing =
  let slot = SlotName.MkSlotName (Text.pack "opponent")
      chosenBy = Effect.ChoosePlayer ChoosePlayer.MkChoosePlayer {ChoosePlayer.scope = PlayerScope.Related PlayerRelation.Opponent, ChoosePlayer.who = Nothing, ChoosePlayer.slot = slot, ChoosePlayer.excluding = Nothing, ChoosePlayer.attaching = Nothing, ChoosePlayer.linked = False, ChoosePlayer.secret = False, ChoosePlayer.chooser = Reference.you, ChoosePlayer.perspective = Reference.you}
      named s = s {Scope.person = Just slot}
      g = Grammar.before "an opponent " (doing (PlayerRef.InSlot slot))
   in Grammar.embed (chosenBy :) (\es -> case es of _ : rest@(_ : _) -> Just rest; _ -> Nothing) g {Grammar.parse = Grammar.parse g . named, Grammar.render = Grammar.render g . named}

-- | "Exchange control of target creature you control and target creature an
-- opponent controls" (CR 701.12b).
exchanged :: Grammar Effect
exchanged =
  let one = Reference.targetPermanent Oracle.Filter.Singular
   in Grammar.embed Effect.ExchangeControl (\e -> case e of Effect.ExchangeControl sides -> Just sides; _ -> Nothing) . Reference.forgetting . Grammar.before "exchange control of " $
        Grammar.choice
          [ Grammar.embed (ControlSides.BetweenSlots . uncurry ControlSlots.MkControlSlots) (\sides -> case sides of ControlSides.BetweenSlots (ControlSlots.MkControlSlots a b) -> Just (a, b); _ -> Nothing) (Grammar.both (Grammar.after one " and ") one),
            Grammar.embed (ControlSides.BetweenSlots . uncurry ControlSlots.MkControlSlots) (\sides -> case sides of ControlSides.BetweenSlots (ControlSlots.MkControlSlots a b) -> Just (a, b); _ -> Nothing) (Grammar.choice [Reference.kindredPair, Reference.strangers]),
            Grammar.embed ControlSides.WithSource (\sides -> case sides of ControlSides.WithSource slot -> Just slot; _ -> Nothing) (Grammar.before (Reference.self <> " and ") one),
            Grammar.embed ControlSides.WithinSlot (\sides -> case sides of ControlSides.WithinSlot slot -> Just slot; _ -> Nothing) (Reference.targetPermanent Oracle.Filter.Plural)
          ]

-- | "Each player gains control of all creatures they own" (CR 108.3).
restored :: Grammar [Effect]
restored =
  let slot = SlotName.MkSlotName (Text.pack "permanent")
      back = gaining (PlayerRef.HolderOfBound Holder.Owner Hop.Itself slot) Duration.Indefinite (ObjectRef.InSlot slot)
      make f = [Effect.ForEach ForEach.MkForEach {ForEach.ref = ObjectRef.EachMatching f, ForEach.members = LoopMembers.Every, ForEach.slot = slot, ForEach.body = Seq.singleton back, ForEach.individually = False, ForEach.payGate = Nothing, ForEach.outcomes = Map.empty, ForEach.order = LoopOrder.Apnap}]
      match es = case es of
        [Effect.ForEach e] | ObjectRef.EachMatching f <- ForEach.ref e -> Just f
        _ -> Nothing
   in Reference.forgetting (Grammar.embed make match (Grammar.before "each player gains control of all " (Grammar.after (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural)) " they own")))

-- | What a player gains control of, and until when: "target creature until end
-- of turn" (CR 613.1b).
controlled :: PlayerRef.PlayerRef -> Grammar Effect
controlled who =
  let objects = Grammar.choice [Reference.objects, Reference.inSlot Reference.targetSpell]
      -- A group is read as 'seized' reads it.
      single = objects {Grammar.parse = Grammar.parse (Grammar.admitting (const (not . isGroup)) objects)}
   in Grammar.embed
        (\(r, duration) -> gaining who duration r)
        (\e -> case e of Effect.GainControl g -> Just (GainControl.ref g, GainControl.duration g); _ -> Nothing)
        (Grammar.both single gainingFor)

gaining :: PlayerRef.PlayerRef -> Duration.Duration -> ObjectRef.ObjectRef -> Effect
gaining who duration r = Effect.GainControl GainControl.MkGainControl {GainControl.duration = duration, GainControl.ref = r, GainControl.slot = Nothing, GainControl.to = who}

gainingFor :: Grammar Duration.Duration
gainingFor = Grammar.choice [Time.trailing, Grammar.exactly "" Duration.Indefinite]

-- | Whether objects are those of a description, which another instruction may
-- stop being so.
isGroup :: ObjectRef.ObjectRef -> Bool
isGroup r = case r of
  ObjectRef.EachMatching f -> f /= Filter.IsSource && f /= Filter.IsHostOfSource
  _ -> False

-- | The slot of a group named once, for the instructions about it.
boundSlot :: SlotName.SlotName
boundSlot = SlotName.MkSlotName (Text.pack "those")

binding :: ObjectRef.ObjectRef -> Effect
binding r = Effect.BindObjects BindObjects.MkBindObjects {BindObjects.objects = r, BindObjects.slot = boundSlot, BindObjects.act = Nothing}

-- | The scope in which "them" is what 'binding' bound.
boundTogether :: Scope.Scope -> Scope.Scope
boundTogether s = s {Scope.antecedent = [boundSlot], Scope.called = [], Scope.gathered = Nothing, Scope.plural = True}

-- | "All creatures until end of turn", which "them" after it means whoever came to
-- control them
-- (docs/decisions/whether-them-includes-a-permanent-whose-control-could-not-be-gained.md).
seized :: PlayerRef.PlayerRef -> Grammar [Effect]
seized who =
  let make (r, duration) = [binding r, gaining who duration (ObjectRef.InSlot boundSlot)]
      match es = case es of
        [Effect.BindObjects o, Effect.GainControl g] -> Just (BindObjects.objects o, GainControl.duration g)
        _ -> Nothing
   in Reference.noting (const boundTogether) (Grammar.embed make match (Grammar.both (Grammar.admitting (const isGroup) Reference.objects) gainingFor))
