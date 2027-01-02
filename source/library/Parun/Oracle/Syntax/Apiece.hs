{-# LANGUAGE Safe #-}

-- | What is chosen or done for each player, each color or each type, in one
-- instruction (CR 608.2d, CR 608.2f): "for each player, choose friend or foe",
-- "for each color, return up to one target card of that color".
module Parun.Oracle.Syntax.Apiece where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Move as Move
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Pile as Pile
import qualified Parun.Oracle.Syntax.Record as Record
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Selecting as Selecting
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.BindPlayers as BindPlayers
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.Chooser as Chooser
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.ChosenCardInGraveyard as ChosenCardInGraveyard
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Effect = Picking.Effect

type Grammar = Reference.Grammar

-- | "For each player, choose friend or foe", after which "each friend" and "each
-- foe" name them.
siding :: Grammar Effect
siding =
  let named = SlotName.MkSlotName (Text.pack "named")
      friends = SlotName.MkSlotName (Text.pack "friends")
      chosen = case Selecting.looping PlayerRelation.AnyPlayer named [Effect.BindPlayers BindPlayers.MkBindPlayers {BindPlayers.players = PlayerRef.InSlot named, BindPlayers.slot = friends}] of
        Effect.ForEach f -> Effect.ForEach f {ForEach.members = LoopMembers.AnyNumber}
        e -> e
   in Reference.noting (\_ s -> s {Scope.friends = Just friends}) (Grammar.exactly "for each player, choose friend or foe" chosen)

-- | "For each color, return up to one target card of that color from your
-- graveyard to your hand": a target for each (CR 601.2c).
hued :: Grammar Effect
hued =
  let mine = Pool.CardsInGraveyard (ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You))
      described = Grammar.before "for each color, return up to one target " (Grammar.after (Noun.filtered (Noun.phrase Noun.Card Oracle.Filter.Singular)) " of that color from your graveyard to your hand")
      slotted f color = (TargetSlot.required mine (Just (Noun.conjunction (Noun.conjuncts f <> [Filter.HasColor color])))) {TargetSlot.count = SlotCount.Printed (TargetCount.upTo 1)}
      slots f = fmap (slotted f) Color.five
      bare slot = do
        fs <- fmap Noun.conjuncts (TargetSlot.filter slot)
        (rest, _) <- List.unsnoc fs
        Just (Noun.conjunction rest)
      returned names = fmap (Move.moving Zone.Hand Nothing LibraryPlacement.defaultValue . ObjectRef.AllOf . fmap ObjectRef.InSlot) (NonEmpty.nonEmpty names)
      heard names s = s {Scope.targeted = Scope.targeted s <> names, Scope.antecedent = [], Scope.called = [], Scope.gathered = Nothing}
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens described,
          Grammar.parse = \s t -> do
            (f, after, rest) <- Grammar.parse described s t
            let (names, others) = List.splitAt (Foldable.length (slots f)) (Scope.supply after)
            e <- foldMap pure (returned names)
            pure (e, heard names after {Scope.slots = Map.union (Map.fromList (zip names (slots f))) (Scope.slots after), Scope.supply = others}, rest),
          Grammar.render = \s e -> do
            names <- case e of
              Effect.MoveToZone m | ObjectRef.AllOf refs <- MoveToZone.ref m -> foldMap pure (traverse (\r -> case r of ObjectRef.InSlot slot -> Just slot; _ -> Nothing) (NonEmpty.toList refs))
              _ -> []
            held <- foldMap pure (traverse (\name -> Map.lookup name (Scope.slots s)) names)
            f <- foldMap (foldMap pure . bare) (take 1 held)
            Monad.guard (returned names == Just e && held == slots f)
            fmap (fmap (heard names)) (Grammar.render described s {Scope.slots = Map.withoutKeys (Scope.slots s) (Set.fromList names)} f)
        }

-- | "For each permanent type, return up to one card of that type from your
-- graveyard to the battlefield" (CR 110.4).
typed :: Grammar Effect
typed =
  let types = CardType.Artifact :| [CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker]
      one t = buried Chooser.TheController PlayerRelation.You (HowMany.UpTo (Just (Quantity.Literal 1))) (Filter.HasCardType t)
   in Grammar.exactly "for each permanent type, return up to one card of that type from your graveyard to the battlefield" (Move.moving Zone.Battlefield Nothing LibraryPlacement.defaultValue (ObjectRef.AllOf (fmap one types)))

buried :: Chooser.Chooser -> PlayerRelation.PlayerRelation -> HowMany.HowMany -> Noun.Conjunct -> ObjectRef.ObjectRef
buried chooser relation n f =
  ObjectRef.ChosenCardInGraveyard
    ChosenCardInGraveyard.MkChosenCardInGraveyard
      { ChosenCardInGraveyard.chooser = chooser,
        ChosenCardInGraveyard.players = ZoneScope.Scoped (PlayerScope.Related relation),
        ChosenCardInGraveyard.filter = f,
        ChosenCardInGraveyard.count = n,
        ChosenCardInGraveyard.total = Nothing,
        ChosenCardInGraveyard.differentIn = Set.empty
      }

-- | "For each card type, you may put a card of that type from among the revealed
-- cards into your hand", or "for each card type among" things counted.
sorted :: Grammar Effect
sorted =
  let tallied =
        Grammar.partial
          (\c -> Monad.guard (Count.Type.aggregation c == Aggregation.Members) *> Just KeywordTally.MkKeywordTally {KeywordTally.scope = Count.Type.scope c, KeywordTally.filter = Count.Type.filter c})
          (\t -> Just Count.Type.MkCount {Count.Type.scope = KeywordTally.scope t, Count.Type.filter = KeywordTally.filter t, Count.Type.aggregation = Aggregation.Members})
          (Grammar.choice [Count.objects Oracle.Filter.Plural, Record.spells Oracle.Filter.Plural])
      among = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before " among " tallied)]
      make pile t = Pile.putting (ObjectRef.ChosenCardFromAmong (Pile.amongst (Scope.cards pile) (HowMany.UpTo Nothing) (Filter.And [])) {ChosenCardFromAmong.onePer = Just (OnePer.CardType t)}) (Zone.Hand, (TapState.Untapped, LibraryPlacement.defaultValue))
      match pile e = case e of
        Effect.MoveToZone m | ObjectRef.ChosenCardFromAmong c <- MoveToZone.ref m, Just (OnePer.CardType t) <- ChosenCardFromAmong.onePer c -> Monad.guard (make pile t == e) *> Just t
        _ -> Nothing
   in Reference.forgetting $
        Pile.from
          (\pile t -> Monad.guard (Scope.act pile == Scope.Revealed) *> Just (make pile t))
          match
          (\_ pile -> pile {Scope.parted = True, Scope.left = Nothing, Scope.sought = Nothing})
          (Grammar.before "for each card type" (Grammar.after among ", you may put a card of that type from among the revealed cards into your hand"))

-- | "For each player, choose a creature card in that player's graveyard. Put
-- those cards onto the battlefield under your control."
raised :: Grammar Effect
raised =
  Reference.forgetting $
    Grammar.embed
      (Move.moving Zone.Battlefield Nothing LibraryPlacement.defaultValue . buried Chooser.TheControllerInEach PlayerRelation.AnyPlayer HowMany.one)
      (\e -> case e of Effect.MoveToZone m | ObjectRef.ChosenCardInGraveyard c <- MoveToZone.ref m -> Just (ChosenCardInGraveyard.filter c); _ -> Nothing)
      (Grammar.before "for each player, choose " (Grammar.after (Cost.articled Noun.Card) " in that player's graveyard. put those cards onto the battlefield under your control"))

-- | "For each player, choose a creature that player controls. Each player
-- sacrifices all creatures they control not chosen this way."
spared :: Grammar [Effect]
spared =
  let holder = SlotName.MkSlotName (Text.pack "player")
      held = Filter.HeldByBound Holder.Controller holder
      slots = zipWith const (fmap (SlotName.MkSlotName . Text.pack) ("chosen" : fmap (\n -> "chosen" <> show n) [2 :: Integer ..]))
      choice_ slot f = case Selecting.choice_ holder slot ((HowMany.one, Noun.conjunction (Noun.conjuncts f <> [held])), Nothing) of
        Effect.ChoosePermanents p -> Effect.ChoosePermanents p {ChoosePermanents.permanents = (ChoosePermanents.permanents p) {ChosenPermanents.chooser = Reference.you}}
        e -> e
      loop fs = Selecting.looping PlayerRelation.AnyPlayer holder (zipWith choice_ (slots fs) fs)
      unloop e = case e of
        Effect.ForEach f -> traverse (\x -> case x of Effect.ChoosePermanents p -> Just (Noun.conjunction (List.delete held (Noun.conjuncts (ChosenPermanents.filter (ChoosePermanents.permanents p))))); _ -> Nothing) (Foldable.toList (ForEach.body f))
        _ -> Nothing
      unheld = Grammar.admitting (const (not . Foldable.any Noun.isHeld . Noun.conjuncts))
      opening = Grammar.choice [Grammar.word "for each player, you choose ", Grammar.word "for each player, choose "]
      picks = Grammar.choice [Grammar.only (Grammar.after (unheld (Cost.articled Noun.Permanent)) " that player controls"), Grammar.admitting (const ((> 1) . Foldable.length)) (Grammar.before "from among the permanents that player controls " (Grammar.listed "and" (unheld (Cost.articled Noun.Permanent))))]
      opened = Grammar.partial (Just . snd) (Just . (,) ()) (Grammar.both opening picks)
      many = unheld (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Plural))
      destroyed f = Effect.Destroy Destroy.MkDestroy {Destroy.ref = ObjectRef.EachMatching f, Destroy.regenerability = Regenerability.Regenerable, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing}
      closing fs =
        let unchosen = fmap (Filter.Not . Filter.IsBound) (slots fs)
            -- Of the one its own controller has (CR 608.2c).
            unlike = fmap (Filter.Not . Filter.Shares Trait.CreatureType . Anchor.Bound (Just Holder.Controller)) (slots fs)
            left make extra before_ after_ =
              let whole f = make (Noun.conjunction (Noun.conjuncts f <> unchosen <> extra))
                  part = fmap (Noun.conjunction . filter (\g -> Foldable.notElem g (unchosen <> extra)) . Noun.conjuncts) . matched
               in Grammar.embed whole part (Grammar.before before_ (Grammar.after many after_))
            matched e = case e of
              Effect.Destroy d | ObjectRef.EachMatching f <- Destroy.ref d -> Just f
              Effect.Sacrifice _ -> Selecting.unsacrificed e
              _ -> Nothing
         in Grammar.choice
              [ left Selecting.sacrificed [] ". each player sacrifices all " " they control not chosen this way",
                left Selecting.sacrificed [] ". then each player sacrifices all other " " they control",
                left destroyed [] ". then destroy all " " except creatures chosen this way",
                if Foldable.length fs == 1 then left Selecting.sacrificed unlike ". then each player sacrifices all other " " they control that don't share a creature type with the chosen creature they control" else Grammar.choice []
              ]
      told es = foldMap (foldMap pure . unloop) (take 1 es)
   in Reference.forgetting $
        Grammar.depending
          opened
          told
          (\fs -> Grammar.partial (\e -> Just [loop fs, e]) (\es -> case es of [l, e] | l == loop fs -> Just e; _ -> Nothing) (closing fs))
