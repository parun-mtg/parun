{-# LANGUAGE Safe #-}

-- What an object did, or had done to it, earlier this turn (CR 608.2i): "that
-- entered this turn", "dealt damage by enchanted creature this turn", "didn't
-- attack this turn".
module Parun.Oracle.Syntax.Past where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActedOn as ActedOn
import qualified Parun.Types.Actor as Actor
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagedParty as DamagedParty
import qualified Parun.Types.DealtDamageTo as DealtDamageTo
import qualified Parun.Types.DeclaredRole as DeclaredRole
import qualified Parun.Types.EnteredZone as EnteredZone
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Lookback as Lookback
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

type Conjunct = Filter.Filter Keyword.Keyword

type Grammar = Grammar.Grammar Scope.Scope

-- | Whether a conjunct says something of the turn's record that has words here.
isPast :: Conjunct -> Bool
isPast f = case f of
  Filter.Not g -> isPast g
  Filter.Or fs -> not (Foldable.null fs) && Foldable.all isPast fs
  Filter.DeclaredThisTurn _ _ -> True
  Filter.AttackedInControllersLastTurn -> True
  Filter.EnteredThisTurn zone -> EnteredZone.to zone == Zone.Battlefield
  Filter.DealtDamageThisTurn {} -> True
  Filter.DealtDamageTo _ -> True
  Filter.ActedOnThisTurn _ -> True
  Filter.TappedToPaySourceThisTurn _ _ -> True
  Filter.ActivatedThisTurn -> True
  Filter.ControlledSinceTurnBegan -> True
  Filter.CountersMovedThisTurn _ _ -> True
  _ -> False

-- | " that attacked this turn", or a shorter way to say it.
clause :: Oracle.Filter.Number -> Grammar Conjunct
clause number =
  let counters = Filter.CountersMovedThisTurn (CounterMotion.Put PlayerRelation.You)
   in Grammar.choice
        [ Grammar.before " that " (did number),
          -- CR 122.6a.
          Grammar.exactly " that they controlled since the beginning of the turn" Filter.ControlledSinceTurnBegan,
          Grammar.exactly " that you've put a counter on this turn" (counters Nothing),
          Grammar.exactly " that you've put one or more +1/+1 counters on this turn" (counters (Just CounterKind.PlusOnePlusOne)),
          Grammar.exactly " dealt damage this turn" (damaged Nothing Nothing False),
          byHost
        ]

-- | What it did, with its verb: "attacked this turn", "was dealt damage this
-- turn".
did :: Oracle.Filter.Number -> Grammar Conjunct
did number =
  let was = case number of
        Oracle.Filter.Singular -> "was "
        Oracle.Filter.Plural -> "were "
      wasn't = case number of
        Oracle.Filter.Singular -> "wasn't "
        Oracle.Filter.Plural -> "weren't "
      has = case number of
        Oracle.Filter.Singular -> "has "
        Oracle.Filter.Plural -> "have "
      hasn't = case number of
        Oracle.Filter.Singular -> "hasn't "
        Oracle.Filter.Plural -> "haven't "
   in Grammar.choice
        [ Grammar.exactly "attacked this turn" attacked,
          Grammar.exactly "blocked this turn" blocked,
          Grammar.exactly "attacked or blocked this turn" (Filter.Or [attacked, blocked]),
          Grammar.exactly "didn't attack this turn" (Filter.Not attacked),
          Grammar.exactly (case number of Oracle.Filter.Singular -> "attacked during its controller's last turn"; Oracle.Filter.Plural -> "attacked during their controller's last turn") Filter.AttackedInControllersLastTurn,
          -- CR 508.6.
          Grammar.exactly "attacked you this turn" (declared (DeclaredRole.Attacked (Just AttackTargetKind.OfPlayer) (Just PlayerRelation.You) Nothing)),
          Grammar.exactly "attacked a battle this turn" (declared (DeclaredRole.Attacked (Just AttackTargetKind.OfBattle) Nothing Nothing)),
          Grammar.exactly "entered this turn" (entered Nothing),
          Scope.rarely (Grammar.exactly "entered the battlefield this turn" (entered Nothing)),
          Grammar.exactly "entered the battlefield under your control this turn" (entered (Just PlayerRelation.You)),
          Grammar.exactly "didn't enter this turn" (Filter.Not (entered Nothing)),
          Scope.rarely (Grammar.exactly "didn't enter the battlefield this turn" (Filter.Not (entered Nothing))),
          Grammar.exactly (was <> "dealt damage this turn") (damaged Nothing Nothing False),
          Scope.rarely (Grammar.exactly (has <> "been dealt damage this turn") (damaged Nothing Nothing False)),
          Grammar.exactly (wasn't <> "dealt damage this turn") (Filter.Not (damaged Nothing Nothing False)),
          Grammar.exactly (was <> "dealt combat damage this turn") (damaged (Just DamageKind.Combat) Nothing False),
          Grammar.exactly (was <> "dealt noncombat damage this turn") (damaged (Just DamageKind.Noncombat) Nothing False),
          -- CR 120.10.
          Grammar.exactly (was <> "dealt excess damage this turn") (damaged Nothing Nothing True),
          dealing,
          -- CR 400.7: since it became the object it is.
          Grammar.exactly (hasn't <> "dealt damage yet") (Filter.Not (dealt Lookback.AsThisObject Nothing DamagedParty.Anyone)),
          -- CR 700.10.
          Grammar.exactly (was <> "activated this turn") Filter.ActivatedThisTurn,
          paying "crewed " (Filter.ActedOnThisTurn (ActedOn.MkActedOn PairedAction.Crew Actor.Candidate)),
          paying "saddled " (Filter.TappedToPaySourceThisTurn (Just KeywordFamily.Saddle) Nothing)
        ]

declared :: DeclaredRole.DeclaredRole PlayerRelation.PlayerRelation Conjunct -> Conjunct
declared = Filter.DeclaredThisTurn AttackWindow.ThisTurn

attacked, blocked :: Conjunct
attacked = declared (DeclaredRole.Attacked Nothing Nothing Nothing)
blocked = declared (DeclaredRole.Blocked Nothing)

-- | It entered the battlefield, under the control of whom if that is asked.
entered :: Maybe PlayerRelation.PlayerRelation -> Conjunct
entered who = Filter.EnteredThisTurn EnteredZone.MkEnteredZone {EnteredZone.from = Set.empty, EnteredZone.to = Zone.Battlefield, EnteredZone.window = EntryWindow.ThisTurn, EnteredZone.under = who, EnteredZone.discarded = False}

-- | It was dealt damage, of this kind, by this, and in excess or not.
damaged :: Maybe DamageKind.DamageKind -> Maybe Conjunct -> Bool -> Conjunct
damaged kind by excess = Filter.DealtDamageThisTurn kind by excess 1 Lookback.ThisTurn

-- | " dealt damage by enchanted creature this turn", as the source is attached.
byHost :: Grammar Conjunct
byHost =
  let named s = Grammar.choice (fmap (\w -> Grammar.exactly (" dealt damage by " <> Text.unpack w <> " this turn") (damaged Nothing (Just Filter.IsHostOfSource) False)) (Scope.host s))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [" dealt damage by "], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s f -> Grammar.render (named s) s f}

-- | It dealt damage, of this kind, to this, so far back (CR 120.1).
dealt :: Lookback.Lookback -> Maybe DamageKind.DamageKind -> DamagedParty.DamagedParty -> Conjunct
dealt window kind party = Filter.DealtDamageTo DealtDamageTo.MkDealtDamageTo {DealtDamageTo.party = party, DealtDamageTo.kind = kind, DealtDamageTo.window = window, DealtDamageTo.dealer = Actor.Candidate}

-- | "Dealt damage to you this turn", of what dealt it (CR 120.1).
dealing :: Grammar Conjunct
dealing =
  let parties =
        [ (" to you", DamagedParty.Related PlayerRelation.You),
          (" to an opponent", DamagedParty.Related PlayerRelation.Opponent),
          (" to a player", DamagedParty.Related PlayerRelation.AnyPlayer),
          (" to ~", DamagedParty.Source),
          ("", DamagedParty.Anyone)
        ]
      kinds = [(" damage", Nothing), (" combat damage", Just DamageKind.Combat)]
   in Grammar.choice $ do
        (damage, kind) <- kinds
        (whom, party) <- parties
        pure (Grammar.exactly ("dealt" <> damage <> whom <> " this turn") (dealt Lookback.ThisTurn kind party))

-- | "Crewed it this turn", "it" being the source, and its name.
paying :: String -> Conjunct -> Grammar Conjunct
paying verb f =
  let -- Nothing named, or the source among what is.
      sourced s = Foldable.null (Scope.antecedent s) || Foldable.elem Target.selfSlot (Scope.antecedent s)
      named s = Grammar.choice (Grammar.exactly (verb <> "~ this turn") f : (Monad.guard (sourced s) *> [Grammar.exactly (verb <> "it this turn") f]))
   in Grammar.MkGrammar {Grammar.opens = Grammar.starting [verb], Grammar.parse = \s t -> Grammar.parse (named s) s t, Grammar.render = \s c -> Grammar.render (named s) s c}
