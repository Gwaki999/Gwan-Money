# Gwan Money

An iOS-only personal income, expense, monthly goal, and daily habit tracker built for a bespoke suit business in **Tanzanian Shillings (`TSh`)**. Crafted in native **SwiftUI** and **SwiftData** with a custom dark **"Glass"** aesthetic.

[![Download Latest IPA](https://img.shields.io/badge/Download-GwanMoney.ipa%20(v1.0.0)-2EE6A6?style=for-the-badge&logo=apple&logoColor=04271B)](https://github.com/Gwaki999/Gwan-Money/releases/latest)
![Platform](https://img.shields.io/badge/Platform-iOS%2017.0%2B-white?style=for-the-badge&logo=swift)
![License](https://img.shields.io/badge/Storage-100%25%20On--Device-F6C768?style=for-the-badge)

---

## Screenshots

| Home | Add Sale or Expense | Stats | Income Goal |
|:---:|:---:|:---:|:---:|
| ![Home](docs/screenshots/01-home.png) | ![Add Entry](docs/screenshots/02-add-entry.png) | ![Stats](docs/screenshots/03-stats.png) | ![Income Goal](docs/screenshots/04-income-goal.png) |

| Habits & Streaks | All Transactions | Profile & Settings |
|:---:|:---:|:---:|
| ![Habits](docs/screenshots/05-habits.png) | ![Transactions](docs/screenshots/06-transactions.png) | ![Profile](docs/screenshots/07-profile.png) |

---

## Features

- **Whole-Shilling (`TSh`) Precision:** Stores all monetary amounts as whole `Int` Tanzanian Shillings (`TSh 1,234,000`) with `en_US` grouping and real Unicode minus signs (`−`).
- **Suit Sales & Expense Tracking:**
  - **Suit Types:** Two-piece, Three-piece, Tuxedo, Blazer, Custom fit, Other.
  - **Expense Categories:** Business costs, Business ads, Shopping, Travel, Entertainment, Other (automatically splits **Business** vs. **Personal** spending).
  - Custom glass numeric keypad with `000` quick-entry and tactile haptics.
- **Stats & Insights:**
  - Weekly, Monthly, and Yearly money flow bar charts (`Swift Charts`), category breakdown donut chart, `% Kept` metric, and automated spending insights.
- **Monthly Income Goal:**
  - Animated gold progress ring, remaining target, days left in the month, needed `TSh / day`, suit-pace estimator based on your average suit sale, 25%–100% milestones, and 3-month Hit/Miss history.
- **Daily Habits & Streaks:**
  - Ships with **No Fap**, **No crazy spending**, and **Grind hard** with 7-day weekly rings, consecutive streak tracking, per-habit local notification reminders, and an optional daily personal-spend limit warning banner.
- **100% Private & On-Device:**
  - No accounts, no servers, no analytics. Includes **Face ID / Passcode lock**, **Hide balance on open**, **CSV export**, and one-tap **Demo Data** in Profile.

---

## Tech Stack

- **Language & UI:** Swift 5.10+, SwiftUI (iOS 17.0+, portrait iPhone, dark mode)
- **Persistence:** SwiftData (`Transaction`, `MonthlyGoal`, `Habit`, `HabitCheckIn`)
- **Charts & Graphics:** Swift Charts + custom `Shape` / `RingView` / `DonutView`
- **System Frameworks:** `LocalAuthentication` (Face ID), `UserNotifications` (local reminders & daily summary)
- **Architecture:** MVVM-light with `@Observable` domain stores (`TransactionStore`, `GoalStore`, `HabitStore`, `SettingsStore`)

---

## Installation

### Option 1: Sideload the Ready `.ipa` (No Xcode Required)
1. Download **`GwanMoney.ipa`** from the [**Latest Release**](https://github.com/Gwaki999/Gwan-Money/releases/latest).
2. Sideload onto your iPhone using **Sideloadly**, **AltStore**, **SideStore**, **Feather**, or **TrollStore** with your Apple ID (works with a free Personal Apple ID).

### Option 2: Build from Source in Xcode
1. Clone the repository:
   ```bash
   git clone https://github.com/Gwaki999/Gwan-Money.git
   cd Gwan-Money
   ```
2. Open `GwanMoney.xcodeproj` in **Xcode 16+**.
3. In **Signing & Capabilities**, select your Apple ID / Personal Team and set a unique Bundle Identifier if needed.
4. Select your iPhone and press **Run (`⌘R`)**.

> **Tip:** A fresh install starts empty. To explore the app with sample data on your phone, open **Profile** (top-right `G` avatar on Home) → **Data** → **Load demo data**.
