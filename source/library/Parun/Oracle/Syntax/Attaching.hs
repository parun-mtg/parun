{-# LANGUAGE Safe #-}

-- What attaches an Aura, Equipment or Fortification to something, or unattaches
-- it (CR 701.3).
module Parun.Oracle.Syntax.Attaching where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.AttachTarget as AttachTarget
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Zone as Zone

type Effect = Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)

type Grammar = Reference.Grammar

-- | What is attached.
data Subject
  = -- | One object.
    One SlotName.SlotName
  | -- | However many a reference names.
    Several ObjectRef.ObjectRef
  deriving (Eq, Show)

-- | What it is attached to.
data Host
  = Bound SlotName.SlotName
  | -- | One of a description, picked as this happens.
    Picked Noun.Conjunct
  deriving (Eq, Show)

attaching :: Grammar Effect
attaching =
  let make (what, host) = case (what, host) of
        (One slot, Bound to)
          | slot == to -> Nothing
          | slot == Target.selfSlot -> Just (Effect.Attach to)
          | otherwise -> Just (Effect.AttachBound AttachBound.MkAttachBound {AttachBound.subject = slot, AttachBound.destination = to})
        (One slot, Picked f) -> Just (Effect.AttachTarget AttachTarget.MkAttachTarget {AttachTarget.slot = slot, AttachTarget.filter = f})
        (Several r, Bound to) -> Just (Effect.AttachAll AttachAll.MkAttachAll {AttachAll.subjects = r, AttachAll.destination = if to == Target.selfSlot then Filter.IsSource else Filter.IsBound to})
        (Several _, Picked _) -> Nothing
      match e = case e of
        Effect.Attach to -> Just (One Target.selfSlot, Bound to)
        Effect.AttachBound b -> Just (One (AttachBound.subject b), Bound (AttachBound.destination b))
        Effect.AttachTarget t -> Just (One (AttachTarget.slot t), Picked (AttachTarget.filter t))
        Effect.AttachAll a -> case AttachAll.destination a of
          Filter.IsSource -> Just (Several (AttachAll.subjects a), Bound Target.selfSlot)
          Filter.IsBound to -> Just (Several (AttachAll.subjects a), Bound to)
          _ -> Nothing
        _ -> Nothing
      one = Grammar.embed One (\w -> case w of One slot -> Just slot; _ -> Nothing)
      bound = Grammar.embed Bound (\h -> case h of Bound slot -> Just slot; _ -> Nothing)
      -- "Another creature" is one other than the host, which is not read (Crown
      -- of the Ages).
      other f = Foldable.any (\g -> case g of Filter.Not (Filter.IsBound _) -> True; Filter.Not Filter.IsSource -> True; _ -> False) (Noun.conjuncts f)
      picked = Grammar.embed Picked (\h -> case h of Picked f -> Just f; _ -> Nothing)
   in Grammar.mentioning " to " . Grammar.partial make (\e -> Monad.mfilter ((== Just e) . make) (match e)) $
        Grammar.before "attach " (Grammar.both (Grammar.choice [one single, Grammar.embed Several (\w -> case w of Several r -> Just r; _ -> Nothing) several]) (Grammar.before " to " (Grammar.choice [bound hosts, picked (Grammar.admitting (const (not . other)) (Cost.articled Noun.Permanent))])))

-- | The source named in passing, so that "it" is still what was named before:
-- "create a 1/1 Germ creature token, then attach ~ to it".
inPassing :: Grammar SlotName.SlotName
inPassing = Grammar.choice [Grammar.exactly Reference.self Target.selfSlot, Reference.granting]

-- | One object as what is attached.
single :: Grammar SlotName.SlotName
single = Grammar.choice [Reference.again inPassing (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular]

-- | One object as what something is attached to.
hosts :: Grammar SlotName.SlotName
hosts = Grammar.choice [Reference.again inPassing (Reference.pronoun "it"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular]

-- | Several objects attached at once, some of them picked as this happens (CR
-- 608.2d).
several :: Grammar ObjectRef.ObjectRef
several =
  let make (n, f) =
        ObjectRef.ChosenPermanents
          ChosenPermanents.MkChosenPermanents
            { ChosenPermanents.filter = f,
              ChosenPermanents.chooser = Reference.you,
              ChosenPermanents.count = n,
              ChosenPermanents.total = Nothing,
              ChosenPermanents.zone = Zone.Battlefield,
              ChosenPermanents.ownZones = Set.empty,
              ChosenPermanents.selection = CardSelection.ByChoice,
              ChosenPermanents.differentIn = Set.empty
            }
      match r = case r of
        ObjectRef.ChosenPermanents c -> Just (ChosenPermanents.count c, ChosenPermanents.filter c)
        _ -> Nothing
      counted n = Grammar.partial (Just . (,) n) (\(m, f) -> Monad.guard (m == n) *> Just f)
      described = Noun.filtered . Noun.phrase Noun.Permanent
   in Grammar.choice
        [ Reference.inSlot (Reference.targetPermanent Oracle.Filter.Plural),
          Reference.inSlot (Reference.pronouns "them"),
          Reference.every "all " Oracle.Filter.Plural,
          Grammar.embed make match $
            Grammar.choice
              [ counted HowMany.one (Cost.articled Noun.Permanent),
                counted (HowMany.UpTo (Just (Quantity.Literal 1))) (Grammar.before "up to one " (described Oracle.Filter.Singular)),
                counted (HowMany.UpTo Nothing) (Grammar.before "any number of " (described Oracle.Filter.Plural))
              ]
        ]

-- | "It" is not read, being the last thing attached, which an instruction to
-- attach leaves unnamed (Unexpected Request).
unattaching :: Grammar Effect
unattaching =
  Grammar.embed Effect.Unattach (\e -> case e of Effect.Unattach r -> Just r; _ -> Nothing) (Grammar.before "unattach " (Reference.inSlot (Grammar.choice [Reference.source, Reference.targetPermanent Oracle.Filter.Singular])))

-- | What an object enters attached to (CR 303.4i, CR 301.5). A creature that
-- died and is returned may be the several cards of a melded permanent, each with
-- a token of its own (Not Dead After All's rulings), which is not read.
entering :: Grammar SlotName.SlotName
entering =
  let several_ s slot = Maybe.isJust (Scope.departed s) && Scope.arrived s == Just slot
   in Grammar.before " attached to " (Grammar.admitting (\s slot -> not (several_ s slot)) hosts)
