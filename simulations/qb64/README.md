# QB64 Monte Carlo Simulator

This folder contains a standalone QB64/QB64-PE simulator for the probability model behind The Ruin Machine. It compares Flat Bet and Martingale play over repeated runs and graphs the bankroll path from the first run for each selected strategy.

The simulator is an educational companion to the ESP32 hardware project. It makes the configured probability, bankroll, and betting rules easy to vary. It uses QB64's pseudorandom <code>RND</code> generator, so its outcomes are not the ESP32's hardware-random outcomes and are not a formal proof about every finite session.

## Requirements and launch

- QB64 or QB64-PE with graphics support
- No external libraries or data files

Open <code>ruin_simulator.bas</code> in the QB64 IDE and press F5. To compile from a terminal with QB64-PE, run this from the repository root:

~~~text
qb64pe -c simulations/qb64/ruin_simulator.bas -o ruin_simulator.exe
.\ruin_simulator.exe
~~~

To run the deterministic checks built into the same source after compiling:

~~~text
.\ruin_simulator.exe --self-test
~~~

## Configuration and controls

At startup, enter a starting bankroll, base bet, win probability, bets per run, run count, and strategy. Press Enter at a prompt to use its displayed default. Currency inputs are whole rupees. Probability accepts a decimal from 0 through 1. Strategy choices are:

1. Flat Bet
2. Martingale
3. Compare both strategies

The default values match the current ESP32 model: Rs. 10,000 starting bankroll, Rs. 100 base bet, 0.495 win probability, and even-money payouts. The corresponding loss probability is 0.505. At these settings the house edge is 1%, and the expected net for a fixed Rs. 100 wager is Rs. -1.

The program allows up to 1,000,000 bets per run and 10,000 runs, with at most 10,000,000 requested bets per strategy. If the requested run count exceeds that workload limit, it asks for a smaller count. These bounds keep the interactive simulator responsive.

After the simulations, the graph screen shows the representative bankroll path or overlays both strategies. Press any key to see aggregate statistics. Press Esc on the graph screen to exit without opening the statistics page.

## Betting and stopping rules

Flat Bet wagers the configured base bet each time. Martingale starts at that base bet, doubles the previous wager after a loss, and resets to the base bet after a win.

The simulator places a wager only when the bankroll can cover the entire scheduled bet. A run is marked bankrupt if it reaches zero or cannot cover its next planned bet. In the second case it ends with any remaining bankroll retained. It does not borrow money or silently reduce the wager.

The ESP32 firmware has a different Martingale edge case: after a loss, it doubles only when the bankroll can fund the doubled amount. Otherwise, it uses the smaller of the remaining bankroll and the previous bet. The simulator uses exact doubling until the next full wager is unaffordable, then stops. This difference is deliberate and does not change the firmware.

## Reading the statistics

- **Average final bankroll** is the mean ending bankroll across all runs for that strategy.
- **Bankruptcy** is the percentage of runs that reached zero or could not fund their next scheduled full wager. A run can be bankrupt with some money left.
- **Survival** is the percentage of runs that completed the requested number of bets with a positive balance.
- **Average bets before ruin** averages the placed bets only among runs marked bankrupt. It is <code>n/a</code> if none went bankrupt.
- **Total wins and losses** count wagers actually placed across all runs.
- **Observed win rate** is total wins divided by placed wagers. Compare it with the configured win probability to see the Law of Large Numbers in repeated samples.
- **Expected net per base wager** uses even-money payout math: base bet × (win probability - loss probability). It is a per-wager reference, not a prediction of the path-dependent final bankroll under Martingale.
- **House edge** is loss probability - win probability; a negative value means the configured model favors the player.

Monte Carlo results vary from run to run. A negative expected value does not mean every simulated session loses, and the graph is one representative path rather than a guarantee.
