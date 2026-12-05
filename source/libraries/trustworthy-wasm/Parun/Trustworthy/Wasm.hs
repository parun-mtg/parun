{-# LANGUAGE Trustworthy #-}
-- A wrapper is inferred Unsafe by design. With -Wsafe off, -Wtrustworthy-safe
-- flags one whose module has since turned Safe.
{-# OPTIONS_GHC -Wno-safe -Wno-unsafe #-}

-- | The JavaScript values Parun's browser glue passes over the wasm backend's
-- FFI, from @GHC.Wasm.Prim@, which its package does not mark Safe.
-- Trustworthy because each is an opaque handle or a pure conversion,
-- breaking neither type safety nor module abstraction. JSString's constructor
-- is exported because the FFI marshals a newtype only when it is in scope.
module Parun.Trustworthy.Wasm
  ( Prim.JSString (..),
    Prim.JSVal,
    Prim.fromJSString,
    Prim.toJSString,
  )
where

import qualified GHC.Wasm.Prim as Prim
