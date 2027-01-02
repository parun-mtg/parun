{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

module Parun.Test where

import qualified Control.Monad.IO.Class as MonadIO
import qualified Control.Monad.Trans.Writer as Writer
import qualified Data.Functor.Identity as Identity
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.AbilitySlotLintSpec
import qualified Parun.ActivateSpec
import qualified Parun.ActivationProhibitionSpec
import qualified Parun.AdventureSpec
import qualified Parun.AlternatingTeamsSpec
import qualified Parun.AnteSpec
import qualified Parun.ArchenemySpec
import qualified Parun.AttackKeywordTriggerSpec
import qualified Parun.AttractionSpec
import qualified Parun.AuraSpec
import qualified Parun.BattleSpec
import qualified Parun.Benchmark.ConfigSpec
import qualified Parun.Benchmark.FlagSpec
import qualified Parun.Benchmark.HarnessSpec
import qualified Parun.BindingSpec
import qualified Parun.BoardEffectSpec
import qualified Parun.BoostersSpec
import qualified Parun.BotSpec
import qualified Parun.CardColorsSpec
import qualified Parun.CardSpec
import qualified Parun.CardTriggerSpec
import qualified Parun.CardsSpec
import qualified Parun.CastPermissionSpec
import qualified Parun.CastProhibitionSpec
import qualified Parun.CastRestrictionSpec
import qualified Parun.CastSpec
import qualified Parun.ClashSpec
import qualified Parun.ClassSpec
import qualified Parun.CloakSpec
import qualified Parun.CodecIntegrationSpec
import qualified Parun.CodecSpec
import qualified Parun.CoinSpec
import qualified Parun.ColorSpec
import qualified Parun.CombatCostSpec
import qualified Parun.CombatEffectSpec
import qualified Parun.CombatSpec
import qualified Parun.CommandLine.Bare.ConfigSpec
import qualified Parun.CommandLine.Bare.FlagSpec
import qualified Parun.CommandLine.CompletionSpec
import qualified Parun.CommandLine.Deck.ConfigSpec
import qualified Parun.CommandLine.Deck.FlagSpec
import qualified Parun.CommandLine.Read.ConfigSpec
import qualified Parun.CommandLine.Read.FlagSpec
import qualified Parun.CommandLine.Scenario.ConfigSpec
import qualified Parun.CommandLine.Scenario.FlagSpec
import qualified Parun.CommandLineSpec
import qualified Parun.CommanderSpec
import qualified Parun.CompanionSpec
import qualified Parun.ConditionSpec
import qualified Parun.ConspiracySpec
import qualified Parun.CopySpec
import qualified Parun.CoreSpec
import qualified Parun.CostSpec
import qualified Parun.CountSpec
import qualified Parun.CounterKeywordTriggerSpec
import qualified Parun.CounterRestrictionSpec
import qualified Parun.CounterspellSpec
import qualified Parun.CrewSpec
import qualified Parun.DamageReplacementSpec
import qualified Parun.DamageSpec
import qualified Parun.DaytimeSpec
import qualified Parun.DecideSpec
import qualified Parun.DecimalSpec
import qualified Parun.DeckListSpec
import qualified Parun.DecksSpec
import qualified Parun.DepartureSpec
import qualified Parun.DetainSpec
import qualified Parun.DiceSpec
import qualified Parun.DraftSpec
import qualified Parun.DriverSpec
import qualified Parun.DungeonSpec
import qualified Parun.EffectLintSpec
import qualified Parun.EmperorSpec
import qualified Parun.EngineSpec
import qualified Parun.EntropySpec
import qualified Parun.EntryReplacementSpec
import qualified Parun.EntryRestrictionSpec
import qualified Parun.EventSpec
import qualified Parun.EventTriggerSpec
import qualified Parun.ExileSpec
import qualified Parun.ExpirySpec
import qualified Parun.Extra.BuilderSpec
import qualified Parun.Extra.ConcurrentSpec
import qualified Parun.Extra.EncodingSpec
import qualified Parun.Extra.EqSpec
import qualified Parun.Extra.ExceptionSpec
import qualified Parun.Extra.IntSpec
import qualified Parun.Extra.IntegerSpec
import qualified Parun.Extra.MonoidSpec
import qualified Parun.Extra.NaturalSpec
import qualified Parun.Extra.OrdSpec
import qualified Parun.Extra.SemigroupSpec
import qualified Parun.Extra.TextSpec
import qualified Parun.Extra.Word32Spec
import qualified Parun.Extra.Word64Spec
import qualified Parun.Extra.Word8Spec
import qualified Parun.FaceDownSpec
import qualified Parun.FilterPositionLintSpec
import qualified Parun.FilterSpec
import qualified Parun.FlipSpec
import qualified Parun.FragmentedSpec
import qualified Parun.GameSpec
import qualified Parun.GoadSpec
import qualified Parun.GrandMeleeSpec
import qualified Parun.HealSpec
import qualified Parun.IngestSpec
import qualified Parun.InitiativeSpec
import qualified Parun.InvestigateSpec
import qualified Parun.Json.ArraySpec
import qualified Parun.Json.BooleanSpec
import qualified Parun.Json.NullSpec
import qualified Parun.Json.NumberSpec
import qualified Parun.Json.ObjectSpec
import qualified Parun.Json.PairSpec
import qualified Parun.Json.PrettySpec
import qualified Parun.Json.StringSpec
import qualified Parun.Json.ValueSpec
import qualified Parun.JsonCodec.ArmSpec
import qualified Parun.JsonCodec.CommonSpec
import qualified Parun.JsonCodec.FieldsSpec
import qualified Parun.JsonPointer.EvaluateSpec
import qualified Parun.JsonPointer.PointerSpec
import qualified Parun.JsonPointer.TokenSpec
import qualified Parun.JsonSchema.DefineSpec
import qualified Parun.JsonSchema.NameSpec
import qualified Parun.JsonSchema.PatternSpec
import qualified Parun.JsonSchema.SchemaSpec
import qualified Parun.JsonSchema.ValidateSpec
import qualified Parun.KeywordTriggerSpec
import qualified Parun.LeavesTriggerSpec
import qualified Parun.LedgerSpec
import qualified Parun.Legality as Legality
import qualified Parun.LegalitySpec
import qualified Parun.LibraryOrderSpec
import qualified Parun.LifeTriggerSpec
import qualified Parun.LimitSpec
import qualified Parun.LimitedSpec
import qualified Parun.ManaSourceSpec
import qualified Parun.ManaSpec
import qualified Parun.ManaSymbolSpec
import qualified Parun.MassEffectSpec
import qualified Parun.MatchScopeSpec
import qualified Parun.MatchSpec
import qualified Parun.MeldSpec
import qualified Parun.MetaSpec
import qualified Parun.ModalSpec
import qualified Parun.MoveCounterSpec
import qualified Parun.MulliganSpec
import qualified Parun.MutateSpec
import qualified Parun.ObjectIdsSpec
import qualified Parun.ObjectRestrictionSpec
import qualified Parun.OracleReadingSpec
import qualified Parun.OracleSpec
import qualified Parun.OutsideTheGameSpec
import qualified Parun.PhasingSpec
import qualified Parun.PlanechaseSpec
import qualified Parun.PlaneswalkerCombatSpec
import qualified Parun.PlaneswalkerSpec
import qualified Parun.Play.Ab.ConfigSpec
import qualified Parun.Play.Ab.PoolSpec
import qualified Parun.Play.Ab.RecordSpec
import qualified Parun.Play.Ab.ReportSpec
import qualified Parun.Play.Ab.ScoreSpec
import qualified Parun.Play.AbSpec
import qualified Parun.Play.BankedSpec
import qualified Parun.Play.BoosterSpec
import qualified Parun.Play.Command.ConfigSpec
import qualified Parun.Play.Command.FlagSpec
import qualified Parun.Play.DraftSpec
import qualified Parun.Play.FitSpec
import qualified Parun.Play.GeneratorSpec
import qualified Parun.Play.KeySpec
import qualified Parun.Play.Match.ConfigSpec
import qualified Parun.Play.Match.FlagSpec
import qualified Parun.Play.OpponentSpec
import qualified Parun.Play.RemovedSpec
import qualified Parun.Play.SeriesSpec
import qualified Parun.Play.SideboardingSpec
import qualified Parun.Play.TournamentSpec
import qualified Parun.PlaySpec
import qualified Parun.PlayerEffectSpec
import qualified Parun.PlayerViewSpec
import qualified Parun.PowerToughnessSpec
import qualified Parun.PreparationSpec
import qualified Parun.PreventionSpec
import qualified Parun.PrintingSpec
import qualified Parun.ProjectionSpec
import qualified Parun.ProtocolSpec
import qualified Parun.PutCounterSpec
import qualified Parun.PuzzleSpec
import qualified Parun.RadSpec
import qualified Parun.RangeOfInfluenceSpec
import qualified Parun.RatingSpec
import qualified Parun.RecordSpec
import qualified Parun.RecruitSpec
import qualified Parun.Registry as Registry
import qualified Parun.RegistrySpec
import qualified Parun.RemoteSeatSpec
import qualified Parun.RemoveCounterSpec
import qualified Parun.ReplacementSpec
import qualified Parun.ReplaySpec
import qualified Parun.ReplySpec
import qualified Parun.ResolveSpec
import qualified Parun.RestampSpec
import qualified Parun.RestartSpec
import qualified Parun.ReversalSpec
import qualified Parun.RingSpec
import qualified Parun.RoomSpec
import qualified Parun.RulesTextSpec
import qualified Parun.SagaSpec
import qualified Parun.ScenarioSpec
import qualified Parun.SealedSpec
import qualified Parun.SearchAimSpec
import qualified Parun.SearchChoicesSpec
import qualified Parun.SearchContestSpec
import qualified Parun.SearchMulliganSpec
import qualified Parun.SearchPolicySpec
import qualified Parun.SearchRolloutSpec
import qualified Parun.SearchSampleSpec
import qualified Parun.SearchSpec
import qualified Parun.SeatingSpec
import qualified Parun.SetupSpec
import qualified Parun.ShieldCounterSpec
import qualified Parun.ShortcutSpec
import qualified Parun.SlugSpec
import qualified Parun.SpaceSculptorSpec
import qualified Parun.Spec as Spec
import qualified Parun.SpecialActionSpec
import qualified Parun.SpeedSpec
import qualified Parun.SplitSecondSpec
import qualified Parun.StationSpec
import qualified Parun.StickerSpec
import qualified Parun.SubtypeSpec
import qualified Parun.TacticsSpec
import qualified Parun.TargetPerPlayerSpec
import qualified Parun.TargetSpec
import qualified Parun.TeamSpec
import qualified Parun.Test.ConfigSpec
import qualified Parun.Test.ContextSpec
import qualified Parun.Test.FlagSpec
import qualified Parun.Test.Runner as Runner
import qualified Parun.Test.RunnerSpec
import qualified Parun.TokenMakingSpec
import qualified Parun.TransformSpec
import qualified Parun.TriggerSpec
import qualified Parun.TurnSpec
import qualified Parun.Types.Card as Card
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.UntapRestrictionSpec
import qualified Parun.Uri.FragmentSpec
import qualified Parun.Uri.PercentSpec
import qualified Parun.Uri.QuerySpec
import qualified Parun.VanguardSpec
import qualified Parun.VariableEffectSpec
import qualified Parun.VisibilitySpec
import qualified Parun.VoteSpec
import qualified Parun.Web.ArtSpec
import qualified Parun.Web.BarSpec
import qualified Parun.Web.BreathSpec
import qualified Parun.Web.BuilderSpec
import qualified Parun.Web.CardIndexSpec
import qualified Parun.Web.CardSpec
import qualified Parun.Web.CardsSpec
import qualified Parun.Web.ClockSpec
import qualified Parun.Web.DeckBrowserSpec
import qualified Parun.Web.DeckFactsSpec
import qualified Parun.Web.DecksSpec
import qualified Parun.Web.DiffSpec
import qualified Parun.Web.DraftingSpec
import qualified Parun.Web.EndingSpec
import qualified Parun.Web.HistorySpec
import qualified Parun.Web.HomeSpec
import qualified Parun.Web.HtmlSpec
import qualified Parun.Web.IconSpec
import qualified Parun.Web.IntermissionSpec
import qualified Parun.Web.JoinSpec
import qualified Parun.Web.LinkSpec
import qualified Parun.Web.LoadingSpec
import qualified Parun.Web.LobbySpec
import qualified Parun.Web.ManaSpec
import qualified Parun.Web.NameSpec
import qualified Parun.Web.NavigateSpec
import qualified Parun.Web.PacksSpec
import qualified Parun.Web.RejoinSpec
import qualified Parun.Web.ReplaySpec
import qualified Parun.Web.RouteSpec
import qualified Parun.Web.ScenarioSpec
import qualified Parun.Web.SeatSpec
import qualified Parun.Web.SeatingSpec
import qualified Parun.Web.SideboardingSpec
import qualified Parun.Web.StopsMenuSpec
import qualified Parun.Web.StopsSpec
import qualified Parun.Web.TableSpec
import qualified Parun.Web.TournamentSpec
import qualified Parun.Web.WireSpec
import qualified Parun.WebCardSpec
import qualified Parun.WebManabrewHostSpec
import qualified Parun.WebManabrewSpec
import qualified Parun.WebQuestionSpec
import qualified Parun.WebSpectatorSpec
import qualified Parun.ZeptoSpec
import qualified Parun.ZoneChangeSpec
import qualified Parun.ZoneReplacementSpec
import qualified Parun.ZoneTriggerSpec

main :: (Stack.HasCallStack) => IO ()
main = Runner.main $ \dataRoot -> do
  let root = Registry.rootIn dataRoot
  cards <- Registry.listNames root
  corpus <- Registry.loadNames root cards
  reference <- Registry.defaultRegistry dataRoot corpus
  Writer.execWriterT $ spec Runner.runner dataRoot reference cards corpus

-- Specs that reach for card data take a registry over the same monad they
-- assert in, and lints of the corpus parun ships take it loaded: every file's
-- path and parse, read once and parsed only as a lint reaches it, so a run
-- whose pattern skips the lints pays for the reads alone. The cases per card
-- file take the files' names from that one listing. The rest need none at
-- all. One registry serves both monads, so every spec shares its index of the
-- whole corpus. A spec reading another of parun's files takes the data
-- directory the command line names.
spec :: (Stack.HasCallStack, MonadIO.MonadIO n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry Identity.Identity -> [Text.Text] -> [(FilePath, Either Text.Text Card.Card)] -> n ()
spec s dataRoot reference cards corpus = do
  let registry :: Registry.Registry IO
      registry = Registry.hoist (pure . Identity.runIdentity) reference
      -- The pool-wide lints' shared survey: a thunk, each face's walks forced
      -- by whichever case reads them first.
      pool = Parun.CardSpec.surveyedPool corpus
      -- The pool-wide Oracle text cases' too, a part at a time.
      survey = Parun.OracleReadingSpec.surveyed corpus
  -- The legality table read once and parsed at the first check that reaches it,
  -- then shared; if it does not parse, Legality.named reports why.
  table <- MonadIO.liftIO (Legality.loadTable (Legality.tablePath dataRoot))
  let checkerNamed = either (const (Legality.named dataRoot)) (Legality.namedIn dataRoot) table
  Parun.AbilitySlotLintSpec.spec s registry corpus pool
  Parun.ActivateSpec.spec s registry
  Parun.ActivationProhibitionSpec.spec s registry
  Parun.AdventureSpec.spec s registry
  Parun.AlternatingTeamsSpec.spec s registry
  Parun.AnteSpec.spec s registry
  Parun.ArchenemySpec.spec s registry
  Parun.AttackKeywordTriggerSpec.spec s registry
  Parun.AttractionSpec.spec s registry
  Parun.AuraSpec.spec s registry
  Parun.BattleSpec.spec s registry
  Parun.Benchmark.ConfigSpec.spec s
  Parun.Benchmark.FlagSpec.spec s
  Parun.Benchmark.HarnessSpec.spec s
  Parun.BindingSpec.spec s
  Parun.BoardEffectSpec.spec s registry
  Parun.BoostersSpec.spec s dataRoot registry
  Parun.CardColorsSpec.spec s registry
  Parun.CardSpec.spec s dataRoot registry corpus pool
  Parun.CardsSpec.spec s dataRoot cards
  Parun.CardTriggerSpec.spec s registry
  Parun.CastPermissionSpec.spec s registry
  Parun.CastProhibitionSpec.spec s registry
  Parun.CastRestrictionSpec.spec s registry
  Parun.CastSpec.spec s registry
  Parun.ClashSpec.spec s registry
  Parun.ClassSpec.spec s registry
  Parun.CloakSpec.spec s registry
  Parun.CodecSpec.spec s
  Parun.CodecIntegrationSpec.spec s registry
  Parun.CoinSpec.spec s registry
  Parun.ColorSpec.spec s registry
  Parun.CombatCostSpec.spec s registry
  Parun.CombatEffectSpec.spec s registry
  Parun.CombatSpec.spec s registry
  Parun.CommandLine.Bare.ConfigSpec.spec s
  Parun.CommandLine.Bare.FlagSpec.spec s
  Parun.CommandLine.CompletionSpec.spec s
  Parun.CommandLine.Deck.ConfigSpec.spec s
  Parun.CommandLine.Deck.FlagSpec.spec s
  Parun.CommandLine.Scenario.ConfigSpec.spec s
  Parun.CommandLine.Scenario.FlagSpec.spec s
  Parun.CommandLine.Read.ConfigSpec.spec s
  Parun.CommandLine.Read.FlagSpec.spec s
  Parun.CommandLineSpec.spec s
  Parun.CommanderSpec.spec s registry
  Parun.CompanionSpec.spec s registry
  Parun.ConditionSpec.spec s registry
  Parun.ConspiracySpec.spec s registry
  Parun.CopySpec.copySpellSpec s registry
  Parun.CopySpec.garthSpec s registry
  Parun.CopySpec.leylineOfResonanceSpec s registry
  Parun.CopySpec.metamorphicAlterationSpec s registry
  Parun.CopySpec.spec s registry
  Parun.CoreSpec.spec s registry
  Parun.CostSpec.spec s registry
  Parun.CounterKeywordTriggerSpec.spec s registry
  Parun.CounterRestrictionSpec.spec s registry
  Parun.CounterspellSpec.spec s registry
  Parun.CountSpec.spec s registry
  Parun.CrewSpec.spec s registry
  Parun.DamageReplacementSpec.spec s registry
  Parun.DamageSpec.spec s registry
  Parun.DaytimeSpec.spec s registry
  Parun.DecideSpec.spec s
  Parun.DecimalSpec.spec s
  Parun.DeckListSpec.spec s dataRoot
  Parun.DepartureSpec.spec s registry
  Parun.DetainSpec.spec s registry
  Parun.DiceSpec.spec s registry
  Parun.DraftSpec.spec s dataRoot registry
  Parun.DriverSpec.spec s registry
  Parun.DungeonSpec.spec s registry
  Parun.EffectLintSpec.spec s registry corpus pool
  Parun.EmperorSpec.spec s registry
  Parun.EngineSpec.spec s registry
  Parun.EntropySpec.spec s
  Parun.EntryReplacementSpec.spec s registry
  Parun.EntryRestrictionSpec.spec s registry
  Parun.EventSpec.spec s registry
  Parun.EventTriggerSpec.spec s registry
  Parun.ExileSpec.spec s registry
  Parun.ExpirySpec.spec s registry
  Parun.Extra.BuilderSpec.spec s
  Parun.Extra.ConcurrentSpec.spec s
  Parun.Extra.EncodingSpec.spec s
  Parun.Extra.EqSpec.spec s
  Parun.Extra.ExceptionSpec.spec s
  Parun.Extra.IntegerSpec.spec s
  Parun.Extra.IntSpec.spec s
  Parun.Extra.MonoidSpec.spec s
  Parun.Extra.NaturalSpec.spec s
  Parun.Extra.Word32Spec.spec s
  Parun.Extra.Word64Spec.spec s
  Parun.LimitedSpec.spec s dataRoot registry
  Parun.Play.BankedSpec.spec s
  Parun.Play.DraftSpec.spec s
  Parun.Play.GeneratorSpec.spec s
  Parun.Play.KeySpec.spec s
  Parun.Play.RemovedSpec.spec s
  Parun.Play.SeriesSpec.spec s
  Parun.Play.TournamentSpec.spec s
  Parun.Play.SideboardingSpec.spec s
  Parun.Play.Ab.ConfigSpec.spec s
  Parun.Play.Ab.PoolSpec.spec s
  Parun.Play.Ab.RecordSpec.spec s
  Parun.Play.Ab.ReportSpec.spec s
  Parun.Play.Ab.ScoreSpec.spec s
  Parun.Play.AbSpec.spec s
  Parun.Play.BoosterSpec.spec s
  Parun.Play.Command.ConfigSpec.spec s
  Parun.Play.Command.FlagSpec.spec s
  Parun.Play.Match.ConfigSpec.spec s
  Parun.Play.Match.FlagSpec.spec s
  Parun.Play.FitSpec.spec s
  Parun.Play.OpponentSpec.spec s
  Parun.Extra.OrdSpec.spec s
  Parun.Extra.SemigroupSpec.spec s
  Parun.Extra.TextSpec.spec s
  Parun.Extra.Word8Spec.spec s
  Parun.FaceDownSpec.spec s registry
  Parun.FilterPositionLintSpec.spec s registry corpus pool
  Parun.FilterSpec.spec s
  Parun.FlipSpec.spec s registry
  Parun.FragmentedSpec.spec s registry
  Parun.GameSpec.spec s registry
  Parun.GoadSpec.spec s registry
  Parun.GrandMeleeSpec.spec s registry
  Parun.HealSpec.spec s registry
  Parun.IngestSpec.spec s dataRoot corpus survey
  Parun.InitiativeSpec.spec s registry
  Parun.InvestigateSpec.spec s registry
  Parun.Json.ArraySpec.spec s
  Parun.Json.BooleanSpec.spec s
  Parun.Json.NullSpec.spec s
  Parun.Json.NumberSpec.spec s
  Parun.Json.ObjectSpec.spec s
  Parun.Json.PairSpec.spec s
  Parun.Json.PrettySpec.spec s
  Parun.Json.StringSpec.spec s
  Parun.Json.ValueSpec.spec s
  Parun.JsonCodec.ArmSpec.spec s
  Parun.JsonCodec.CommonSpec.spec s
  Parun.JsonCodec.FieldsSpec.spec s
  Parun.JsonPointer.EvaluateSpec.spec s
  Parun.JsonPointer.PointerSpec.spec s
  Parun.JsonPointer.TokenSpec.spec s
  Parun.JsonSchema.DefineSpec.spec s
  Parun.JsonSchema.NameSpec.spec s
  Parun.JsonSchema.PatternSpec.spec s
  Parun.JsonSchema.SchemaSpec.spec s
  Parun.JsonSchema.ValidateSpec.spec s
  Parun.KeywordTriggerSpec.spec s registry
  Parun.LeavesTriggerSpec.spec s registry
  Parun.LedgerSpec.spec s registry
  Parun.LibraryOrderSpec.spec s registry
  Parun.LifeTriggerSpec.spec s registry
  Parun.ManaSourceSpec.spec s registry
  Parun.ManaSpec.spec s registry
  Parun.ManaSymbolSpec.spec s registry
  Parun.MassEffectSpec.spec s registry
  Parun.MatchScopeSpec.spec s registry
  Parun.MeldSpec.spec s registry
  Parun.ModalSpec.spec s registry
  Parun.MoveCounterSpec.spec s registry
  Parun.MulliganSpec.spec s registry
  Parun.MutateSpec.spec s registry
  Parun.OracleReadingSpec.spec s dataRoot corpus survey
  Parun.OracleSpec.spec s
  Parun.OutsideTheGameSpec.spec s registry
  Parun.PhasingSpec.spec s registry
  Parun.PlanechaseSpec.spec s registry
  Parun.PlaneswalkerCombatSpec.spec s registry
  Parun.PlaneswalkerSpec.spec s registry
  Parun.PlaneswalkerSpec.tamiyoMinusXSpec s registry
  Parun.PlayerViewSpec.spec s registry
  Parun.PlayerEffectSpec.spec s registry
  Parun.PowerToughnessSpec.spec s registry
  Parun.PreparationSpec.spec s registry
  Parun.PreventionSpec.spec s registry
  Parun.PrintingSpec.spec s dataRoot registry
  Parun.ProjectionSpec.spec s registry
  Parun.PutCounterSpec.spec s registry
  Parun.RadSpec.spec s registry
  Parun.RangeOfInfluenceSpec.spec s registry
  Parun.RatingSpec.spec s registry
  Parun.RecruitSpec.spec s registry
  Parun.LimitSpec.spec s registry
  Parun.ShortcutSpec.spec s registry
  Parun.RegistrySpec.spec s dataRoot
  Parun.RemoveCounterSpec.spec s registry
  Parun.ReplacementSpec.spec s registry
  Parun.ReplaySpec.spec s registry
  Parun.ResolveSpec.spec s registry
  Parun.RestampSpec.spec s registry
  Parun.ReversalSpec.spec s registry
  Parun.RingSpec.spec s registry
  Parun.RoomSpec.spec s registry
  Parun.ObjectIdsSpec.spec s
  Parun.ObjectRestrictionSpec.spec s registry
  Parun.SagaSpec.spec s registry
  Parun.ProtocolSpec.spec s registry
  Parun.RemoteSeatSpec.spec s registry
  Parun.RestartSpec.spec dataRoot s registry
  Parun.RulesTextSpec.spec s registry
  Parun.RemoteSeatSpec.keepingSpec s
  Parun.BotSpec.spec s registry
  Parun.PlaySpec.spec s registry
  Parun.PlaySpec.gameSpec s registry
  Parun.RecordSpec.spec s registry
  Parun.RecordSpec.recordingSpec s
  Parun.MatchSpec.spec s registry
  Parun.MetaSpec.spec s registry
  Parun.DecksSpec.spec s dataRoot registry checkerNamed
  Parun.LegalitySpec.spec s dataRoot registry reference checkerNamed
  Parun.ReplySpec.spec s registry
  Parun.PuzzleSpec.corpusSpec dataRoot s registry
  Parun.PuzzleSpec.spec s registry
  Parun.ScenarioSpec.corpusSpec dataRoot s registry
  Parun.ScenarioSpec.loadSpec dataRoot s
  Parun.ScenarioSpec.perturbSpec s registry
  Parun.ScenarioSpec.referenceSpec dataRoot s
  Parun.ScenarioSpec.spec s registry
  Parun.SealedSpec.spec s dataRoot registry
  Parun.SearchSampleSpec.spec s registry
  Parun.SearchRolloutSpec.spec s registry
  Parun.SearchSpec.spec s registry
  Parun.SearchAimSpec.spec s registry
  Parun.SearchChoicesSpec.spec s registry
  Parun.SearchContestSpec.spec s registry
  Parun.SearchPolicySpec.spec s registry
  Parun.SearchMulliganSpec.spec s registry
  Parun.SearchSampleSpec.poolSpec dataRoot s registry
  Parun.SeatingSpec.spec s registry
  Parun.SetupSpec.spec s registry
  Parun.ShieldCounterSpec.spec s registry
  Parun.SlugSpec.spec s
  Parun.SpaceSculptorSpec.spec s registry
  Parun.SpecialActionSpec.spec s registry
  Parun.SpeedSpec.spec s registry
  Parun.SplitSecondSpec.spec s registry
  Parun.StationSpec.spec s registry
  Parun.StickerSpec.spec s dataRoot registry
  Parun.SubtypeSpec.spec s dataRoot
  Parun.TacticsSpec.spec s registry
  Parun.TargetPerPlayerSpec.spec s registry
  Parun.TargetSpec.spec s registry
  Parun.TeamSpec.spec s registry
  Parun.Test.ConfigSpec.spec s
  Parun.Test.ContextSpec.spec s
  Parun.Test.FlagSpec.spec s
  Parun.Test.RunnerSpec.spec s
  Parun.TokenMakingSpec.spec s registry
  Parun.TransformSpec.spec s registry
  Parun.TriggerSpec.spec s registry
  Parun.TurnSpec.spec s registry
  Parun.UntapRestrictionSpec.spec s registry
  Parun.Uri.FragmentSpec.spec s
  Parun.Uri.PercentSpec.spec s
  Parun.Uri.QuerySpec.spec s
  Parun.VanguardSpec.spec s registry
  Parun.VariableEffectSpec.spec s registry
  Parun.VisibilitySpec.spec s registry
  Parun.VoteSpec.spec s registry
  Parun.Web.ArtSpec.spec s
  Parun.Web.BarSpec.spec s
  Parun.Web.CardSpec.spec s
  Parun.Web.DiffSpec.spec s
  Parun.Web.DraftingSpec.spec s
  Parun.Web.EndingSpec.spec s
  Parun.Web.HtmlSpec.spec s
  Parun.Web.HomeSpec.spec s
  Parun.Web.HistorySpec.spec s
  Parun.Web.LoadingSpec.spec dataRoot s
  Parun.Web.BuilderSpec.spec s
  Parun.Web.CardIndexSpec.spec s
  Parun.Web.CardsSpec.spec s
  Parun.Web.BreathSpec.spec s
  Parun.Web.ClockSpec.spec s
  Parun.Web.LobbySpec.spec s
  Parun.Web.DeckBrowserSpec.spec s
  Parun.Web.DeckFactsSpec.spec s dataRoot reference corpus
  Parun.Web.DecksSpec.spec s
  Parun.Web.IntermissionSpec.spec s
  Parun.Web.JoinSpec.spec s
  Parun.Web.LinkSpec.spec s
  Parun.Web.IconSpec.spec s
  Parun.Web.ManaSpec.spec s
  Parun.Web.NameSpec.spec s
  Parun.Web.PacksSpec.spec s
  Parun.Web.RejoinSpec.spec s
  Parun.Web.SeatingSpec.spec s
  Parun.Web.SideboardingSpec.spec s
  Parun.Web.StopsMenuSpec.spec s
  Parun.Web.StopsSpec.spec s
  Parun.Web.TableSpec.spec s
  Parun.Web.TournamentSpec.spec s
  Parun.Web.ReplaySpec.spec s
  Parun.Web.RouteSpec.spec s
  Parun.Web.NavigateSpec.spec s
  Parun.Web.ScenarioSpec.spec s
  Parun.Web.SeatSpec.spec s
  Parun.Web.SeatSpec.readingSpec s
  Parun.Web.WireSpec.spec s
  Parun.WebCardSpec.spec s registry
  -- One scan of the scenarios for both the specs that replay one of each kind.
  scan <- MonadIO.liftIO (Parun.WebQuestionSpec.scanned dataRoot)
  Parun.WebManabrewHostSpec.spec s registry
  Parun.WebManabrewSpec.spec s registry
  Parun.WebManabrewSpec.corpusSpec s scan registry
  Parun.WebQuestionSpec.spec s registry
  Parun.WebSpectatorSpec.spec s registry
  Parun.WebQuestionSpec.corpusSpec dataRoot s scan registry
  Parun.WebQuestionSpec.subgameSpec dataRoot s registry
  Parun.WebQuestionSpec.replaySpec dataRoot s registry
  Parun.WebQuestionSpec.multiplayerSpec dataRoot s registry
  Parun.WebQuestionSpec.shapedSpec dataRoot s registry
  Parun.ZeptoSpec.spec s
  Parun.ZoneChangeSpec.spec s registry
  Parun.ZoneReplacementSpec.spec s registry
  Parun.ZoneTriggerSpec.spec s registry
