{-# LANGUAGE Safe #-}

-- | The stage's engine (Parun.Web.Stage): a game of two against the search
-- bot, behind the worker @source/web/stage/engine.js@ wraps its calls in.
module Parun.Browser.Stage where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.IORef as IORef
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Browser as Browser
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Exceptions.Conceded as Conceded
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Key as Key
import qualified Parun.Play.Opponent as Opponent
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Registry as Registry
import qualified Parun.Trustworthy.Wasm as Prim
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.Observer as Observer
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Web.Manabrew.Ask as Ask
import qualified Parun.Web.Manabrew.Match as Match
import qualified Parun.Web.Manabrew.View as View
import qualified Parun.Web.Manabrew.Wire as Wire
import qualified Parun.Web.Stage as Stage

-- | A JavaScript function playing one match: from its config (Stage.configOf),
-- a promise of how it ended.
type Player = Prim.JSVal

-- | The engine over the mounted data, read once for every match.
load :: (Stack.HasCallStack) => IO Player
load = do
  (registry, _, _) <- Registry.loadBundled Browser.dataRoot
  wrap $ \config -> do
    ended <- either (pure . Left . pure) (play registry) (Common.parse (textOf config) >>= Stage.configOf)
    pure . jsOf . Common.render $ case ended of
      Left problems -> Stage.refusing problems
      Right outcome -> Stage.ending outcome

-- | One match, the page's seat the first and the search bot's the second:
-- each scene given to the page as it comes, each question awaited there, and
-- how it ended, or what is wrong with the decks.
play :: (Stack.HasCallStack) => Registry.Registry Identity.Identity -> Stage.Config -> IO (Either [Text.Text] (Either Text.Text (Maybe PlayerId.PlayerId)))
play registry config = do
  let (mine, theirs) = Stage.decks config
      listed :: [Text.Text] -> Either [Text.Text] [DeckList.Listed]
      listed = traverse (Command.loadText registry "deck")
      -- A list known that does not read is none the bot can guess.
      guesses :: [(Natural.Natural, Deck.Deck)]
      guesses = foldMap (either (const []) (fmap ((,) 1 . DeckList.deck)) . listed . pure) (Stage.known config)
      (you, bot) = (Command.idOf 1, Command.idOf 2)
      table =
        View.MkTable
          { View.seats = you :| [bot],
            View.naming = Naming.MkNaming (Map.fromList [(you, fst (Stage.names config)), (bot, snd (Stage.names config))]),
            View.prints = Map.empty
          }
      options =
        PlayOptions.none
          { PlayOptions.json = True,
            PlayOptions.bots = Map.singleton 2 (Opponent.budgetAt (Stage.level config) PlayOptions.budget, Opponent.weightsOf Persona.MkBalanced),
            PlayOptions.thinkLimit = 2500
          }
  case listed [mine, theirs] of
    Left problems -> pure (Left problems)
    Right lists -> do
      latestRef <- IORef.newIORef Nothing
      marksRef <- IORef.newIORef Map.empty
      shownRef <- IORef.newIORef Nothing
      memoryRef <- IORef.newIORef Match.unremembered
      settingRef <- IORef.newIORef (Stage.setting config)
      let decks = fmap DeckList.deck lists
          reference :: Registry.Registry IO
          reference = Registry.hoist (pure . Identity.runIdentity) registry
          -- The game as it stands, unless the page shows it so already.
          present deciding gs = do
            marks <- IORef.readIORef marksRef
            shown <- IORef.readIORef shownRef
            let (read', value) = Stage.scene marks deciding (View.boardFor table (Just you) gs)
            Monad.when (Just value /= shown) $ do
              IORef.writeIORef marksRef read'
              IORef.writeIORef shownRef (Just value)
              showJs (jsOf (Common.render value))
          watching =
            Observer.MkObserver
              { Observer.before = \asked -> do
                  allowed <- Game.offeredNames reference asked
                  Game.underneath $ do
                    IORef.writeIORef latestRef (Just (Asked.game asked, allowed))
                    Foldable.for_ (AskedOf.deciderOf (Asked.prompt asked)) (\seat -> present (Just seat) (Asked.game asked)),
                Observer.after = \_ _ -> pure ()
              }
          concede :: IO R.Reply
          concede = Exception.Extra.throw (Conceded.MkConceded (PlayerId.unwrap you))
          exchange request = do
            setting <- IORef.readIORef settingRef
            remembered <- IORef.readIORef memoryRef
            let (settled, after) = Match.settle setting remembered request
            IORef.writeIORef memoryRef after
            latest <- IORef.readIORef latestRef
            case (settled, latest) of
              (Just reply, _) -> pure (Just (Right reply))
              (Nothing, Just (gs, allowed)) -> do
                let board = maybe (View.boardFor table (Just you) gs) (View.boardOf table gs) (Request.view request)
                    context = Ask.MkContext {Ask.board = board, Ask.nameable = allowed, Ask.request = request}
                case Ask.ask context of
                  Just asked -> Just . Right <$> answering (Match.MkPending gs allowed request) context Nothing asked
                  Nothing -> pure Nothing
              _ -> pure Nothing
          answering :: Match.Pending -> Ask.Context -> Maybe Text.Text -> Ask.Ask -> IO R.Reply
          answering pending context refused asked = do
            said <- askJs (jsOf (Common.render (Stage.asking context asked refused)))
            case Common.parse (textOf said) >>= Stage.saidOf of
              Left problem -> answering pending context (Just problem) asked
              Right Stage.MkConcede -> concede
              Right (Stage.MkSaid setting output) -> do
                IORef.writeIORef settingRef setting
                case Ask.respond asked output of
                  Left problem -> answering pending context (Just (Wire.message problem)) asked
                  Right (Ask.MkNext next) -> answering pending context Nothing next
                  Right (Ask.MkAnswer extra reply) -> reply <$ IORef.modifyIORef' memoryRef (Match.remember pending extra)
      case NonEmpty.nonEmpty decks of
        Nothing -> pure (Left [Text.pack "no decks"])
        Just seated -> do
          let prior = maybe Sample.known (Sample.inferred []) (NonEmpty.nonEmpty guesses)
          seed <- Key.fresh
          (outcome, _) <- Command.game (const (pure ())) (Text.pack "the stage") exchange (pure Nothing) (const (pure ())) [watching] (pure ()) (pure options) prior registry GameSettings.plain seated seed
          Foldable.for_ outcome (present Nothing . snd)
          pure (Right (fmap (View.winner . fst) outcome))

textOf :: Prim.JSString -> Text.Text
textOf = Text.pack . Prim.fromJSString

jsOf :: Text.Text -> Prim.JSString
jsOf = Prim.toJSString . Text.unpack

foreign import javascript "wrapper"
  wrap :: (Prim.JSString -> IO Prim.JSString) -> IO Player

foreign import javascript unsafe "globalThis.parunScene($1)"
  showJs :: Prim.JSString -> IO ()

foreign import javascript safe "await globalThis.parunAsk($1)"
  askJs :: Prim.JSString -> IO Prim.JSString
