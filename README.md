# Taash Toli

Play ten card games in a responsive Flutter web lobby. Choose **Play solo** for a table with computer players, or **Create a room** and share the six-letter code or invite link. Friends can join from their own phones. At partnership tables, choose opposite seats before the host deals.

Hold your phone sideways at the table. Your hand runs across the bottom, and illustrated portraits show the other seats around the felt. The gold marker shows whose turn it is. Drag a highlighted card onto the felt or tap it to play, use the sort button to switch between suit and rank, or swipe a long hand to reach its last cards. In trick-taking games, each card lands on the side of the player who played it. The speaker toggles button clicks and card sounds. The music button controls the quiet plucked-string loop and remembers your preference. Winners see paper poppers and fireworks once per deal. Players who prefer reduced motion see the win message and trophy.

A shrinking ring around the active portrait counts down 20 seconds for a human player. Bots wait three seconds before each decision, with the same ring showing their remaining time. Looking at Teen Patti cards, drawing in Rummy, and selecting a Seep card use the same turn clock. When time runs out, Teen Patti folds, Poker checks if possible and otherwise folds, and the other games make a legal move for the player.

Teen Patti seats show **Blind**, **Seen** or **Folded**. Looking lets you see your own cards. Folding lets you watch the rest of the deal. At the end, every Teen Patti and Poker hand is shown face up on the felt, including folded hands. Rummy shows final hands. Games where cards leave the hand during play show each seat’s dealt cards.

The library includes Teen Patti, Poker (Texas Hold’em), Thulla (Bhabhi or Pabi), Dehla Pakad, Call Break, Indian Rummy, Twenty-Nine, Seep, Court Piece and Teen Do Panch. Each match lasts one deal and uses points. Open **Rules** at a table to see its house rules, including bidding, trump, scoring and tie-breakers.

Thulla has four-seat solo practice, private rooms and a four-person public quick match. The public table deals when all four players arrive. A private room also supports table voice. The Thulla table shows the led suit, the highest eligible card and where a cut sends the pile. Its final two-player draw follows [Sirra Games’ published Thulla rules](https://www.sirragames.com/games/thulla-masters/how-to-play).

## Run the complete build

Install Node.js 22 or later, then run these commands from the repository root.

```sh
npm ci --omit=dev
npm start
```

Open [the local lobby](http://127.0.0.1:9317). The server serves the compiled Flutter app in `dist/` and handles room requests under `/api/rooms`.

To play across devices on the same Wi-Fi, start the server with `HOST=0.0.0.0 PORT=9317 npm start` and open the host computer’s LAN address with port 9317 on each device. Create the room from that LAN address so the invite link works for guests.

## Live rooms

The host deals when everyone is seated. Computer players fill the seats needed for the selected game. Refreshing the same browser tab restores the player’s seat and hand. If a player leaves mid-deal, a bot covers the seat. If the host leaves, another room member becomes host.

Room state lives in a single Node process. A restart clears the tables, and rooms expire after two hours of inactivity. To host the live app, run the server behind an HTTPS endpoint that forwards both the lobby and API requests to that process.

## Table voice

In a private room, open the headset button **Table voice**, choose **Join voice**, and allow the microphone. Other players at the same table can join before or during a deal. The mic button mutes your own voice. In the panel, the speaker beside a player silences that person for you. **Leave voice** keeps your game seat. Leaving the table or refreshing releases the microphone. Rejoining voice always takes a tap.

Phone browsers require a trusted HTTPS address for microphones. The HTTP LAN link supports gameplay. For local testing, open the loopback address on the Mac. To serve HTTPS directly, provide a trusted certificate that covers the hostname your phones use and its private key outside the repository:

```sh
TLS_CERT_FILE=/path/to/fullchain.pem TLS_KEY_FILE=/path/to/privkey.pem HOST=0.0.0.0 PORT=9443 npm start
```

An HTTPS reverse proxy can also forward the game and WebSocket upgrades on `/api/rooms/<code>/voice` to the same Node process. Preserve the original Host header. Each voice connection authenticates with the current seat. The server forwards live audio only to other voice participants in that room and keeps no recordings. Audio uses mono 16 kHz PCM over the same connection, about 32 KB/s per active microphone per receiving player. A four-player call can use about 384 KB/s of server outbound audio when all four mics are open.

## Develop and test

The checked-in release was built with Flutter 3.50.2. To check the Dart source and rebuild the release, run:

```sh
flutter pub get
flutter analyze
flutter test
flutter build web --release --no-web-resources-cdn --output dist
```

Run the game-engine and room-service tests with `npm test`. For the browser suite, install Google Chrome and run:

```sh
npm ci
npm run test:browser
npm run test:browser -- --live
npm run test:voice
```

The voice check uses four independent Chrome sessions with synthetic microphones and a fifth session at another table. It measures the mixed audio output and checks muting, leaving, refresh and rejoining during play.

The first browser run plays all ten games solo. The second creates a private room for each game, joins from a separate mobile-sized browser, refreshes the guest’s tab, plays to a result and starts a rematch. The Court Piece checks drag a card onto the felt from each human seat and verify that rotating and sorting on a phone preserve the hand and seat. To check one game, append its ID, for example `npm run test:browser -- --live poker`.

## Credits

The welcome wordmark, veranda, player portraits and illustrated face cards were created for Taash Toli. The game library artwork incorporates public-domain playing cards by Byron Knoll. DM Sans and DM Serif Text are distributed under the SIL Open Font License. [Playing cards](https://byronknoll.blogspot.com/2011/03/vector-playing-cards.html) · [DM Sans license](assets/fonts/OFL-DMSans.txt) · [DM Serif Text license](assets/fonts/OFL-DMSerifText.txt)

Rules vary across regions and families. For background on the games and their variants, see [Pagat’s guide to card games in India](https://www.pagat.com/national/india.html).
