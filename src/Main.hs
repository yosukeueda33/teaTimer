module Main (main) where

import qualified Prelude as P 
import Lib
import Language.Copilot hiding (alwaysBeen, since)
import Copilot.Language.Spec
import Copilot.Language.Stream
import Copilot.Compile.C99
import Lib (oneShotRise, alwaysBeen', debounceRise, debounce, srsFF, once', weakPrevious, atLast, oneShotRise')
import qualified Data.Bifunctor as BF

rawSensorValue = extern "sensorValue" Nothing :: Stream Bool

blink :: Word16 -> Stream Bool
blink len = toggle $ clk1 (period len) (phase 0)

blink' :: Word16 -> Word16 -> Stream Bool
blink' len ph = toggle
              $ clk1 (period len) (phase 0) || clk1 (period len) (phase ph)

data MyState =   Awake | SelectOneMin | SelectOneHalfMin
               | Counting | Finish | Sleep
                deriving (Enum)

caseAction :: Stream Word8 -> [(Stream Word8, Stream Bool)] -> Stream Bool
caseAction cAse l = f l false
  where
    f :: [(Stream Word8, Stream Bool)] -> (Stream Bool -> Stream Bool)
    f = foldl (\acc (s, a) -> (\x -> acc $ mux (cAse == s) a x)) id

bmmap f1 f2 = map (BF.bimap f1 f2)

stateToBlink :: Stream Word8 -> Stream Bool
stateToBlink nowState = caseAction nowState $ bmmap (Const . myStateToW8) id  
                              [
                                (Awake, true)
                              , (SelectOneMin, blink' 250 50)
                              , (SelectOneHalfMin, blink' 50 10)
                              , (Counting, blink 1000)
                              , (Finish, blink 50)
                              , (Sleep, false)
                              ]

myStateToW8 :: MyState -> Word8
myStateToW8 x = toEnum (P.fromEnum x)

myStateFlow ::Stream Bool -> Stream Bool -> Stream Bool
            -> [(Stream Word8, [(Stream Bool, Stream Word8)])]
myStateFlow btn startTimer countTimer = bmmap cvt (bmmap id cvt)
                      [
                        (Sleep, [(rise, Awake)])
                      , (Awake, [(fall, SelectOneMin)
                                ,(hold, Finish)])
                      , (SelectOneMin, [(fall, SelectOneHalfMin)
                                       ,(startTimer, Counting)
                                       ,(hold, Finish)])
                      , (SelectOneHalfMin, [(startTimer, Counting)
                                           ,(hold, Finish)])
                      , (Counting, [(countTimer, Finish)
                                   ,(hold, Finish)])
                      , (Finish, [(fall, Sleep)])
                      ]
  where
    cvt = Const . myStateToW8
    rise = oneShotRise' btn
    fall = oneShotFall' btn
    hold = oneShotRise' $ alwaysBeen' (Const (500::Word16)) btn

myState :: Stream Bool -> Stream Word8
myState btn = state
  where
    state = [myStateToW8 Sleep] ++ nextState
    countLen = [0] ++
                mux (state == (Const $ myStateToW8 SelectOneMin))
                  (Const (30000::Word16))
                  (mux (state == (Const $ myStateToW8 SelectOneHalfMin))
                    (Const (45000::Word16)) (Const 0))
    nextState = stateFlow (myStateFlow btn startTimer countTimer) state
    startTimer, countTimer :: Stream Bool
    startTimer = oneShotRise' $ holdState SelectOneMin || holdState SelectOneHalfMin
    countTimer = timer countLen (oneShotRise (state == Const (myStateToW8 Counting)))
    holdState s = alwaysBeen' (Const (1500::Word16)) $ state == Const (myStateToW8 s)


spec :: Spec
spec = do
  let state = myState rawSensorValue -- $ debounce (Const (20::Word16)) rawSensorValue :: Stream Word8
  trigger "change_led" true [arg $ stateToBlink state]
  trigger "goto_sleep" (oneShotRise' $ state == (Const $ myStateToW8 Sleep)) []

main :: IO ()
main = do
  reify spec >>= compile "copilot_cords"