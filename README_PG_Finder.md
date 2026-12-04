::: {align="center"}
# 🏠 PG Finder

### Smart PG Accommodation Finder & Management Platform

```{=html}
<p>
```
`<img src="https://img.shields.io/badge/Flutter-3.32.2-02569B?logo=flutter&logoColor=white" alt="Flutter">`{=html}
`<img src="https://img.shields.io/badge/Dart-3.8.1-0175C2?logo=dart&logoColor=white" alt="Dart">`{=html}
`<img src="https://img.shields.io/badge/Node.js-Backend-339933?logo=nodedotjs&logoColor=white" alt="Node.js">`{=html}
`<img src="https://img.shields.io/badge/Express.js-API-000000?logo=express&logoColor=white" alt="Express">`{=html}
`<img src="https://img.shields.io/badge/MongoDB-Database-47A248?logo=mongodb&logoColor=white" alt="MongoDB">`{=html}
`<img src="https://img.shields.io/badge/Firebase-Services-FFCA28?logo=firebase&logoColor=black" alt="Firebase">`{=html}
```{=html}
</p>
```
`<img src="https://readme-typing-svg.demolab.com?font=Fira+Code&weight=600&size=20&pause=1000&color=2F80ED&center=true&vCenter=true&width=700&lines=Find+your+perfect+PG+with+PG+Finder;Discover+%E2%80%A2+Compare+%E2%80%A2+Connect;A+smarter+way+to+find+your+next+stay" alt="Animated PG Finder tagline">`{=html}

**Discover nearby PGs. Compare facilities. Connect with owners.**

[Features](#-features) · [Architecture](#-system-architecture) ·
[Technology](#-technology-stack) · [Setup](#-getting-started) ·
[Screenshots](#-screenshots)
:::

------------------------------------------------------------------------

## 📌 About the Project

**PG Finder** is a cross-platform mobile application designed to make
Paying Guest (PG) accommodation discovery and management easier.

Students and working professionals can explore PG accommodations,
compare rent and facilities, save favourites, submit enquiries and
communicate with property owners. PG owners can publish and manage
listings, respond to enquiries and connect with interested users.

The application has two main roles:

-   **User:** discovers and evaluates PG accommodations.
-   **PG Owner:** creates and manages PG listings and responds to
    enquiries.

> **Project status:** This README describes the project scope and the
> features reported as implemented during development. Before publishing
> a release, confirm each feature against the current code and deployed
> environment. Replace the screenshot placeholders with genuine
> application screenshots.

## ✨ Features

### 👤 User Application

  -----------------------------------------------------------------------
  Feature                             Explanation
  ----------------------------------- -----------------------------------
  Authentication                      Account registration and login,
                                      including Google Sign-In
                                      integration.

  Profile                             Manage personal, student or
                                      employee information.

  Nearby PG discovery                 Find accommodation using
                                      location-based discovery where
                                      permissions and location services
                                      are available.

  Search and filters                  Filter by rent, gender preference,
                                      AC, food and sharing options.

  PG details                          View property information,
                                      facilities, rent and photographs.

  Map view                            Explore PG locations using
                                      MapLibre.

  Favourites                          Save and revisit preferred PG
                                      listings.

  Compare PGs                         Compare selected properties by
                                      rent, facilities, sharing and
                                      location.

  Booking enquiry                     Send an enquiry to the owner with
                                      move-in details and a message.

  Chat                                Communicate with the relevant PG
                                      owner.

  Ratings and reviews                 Share and view accommodation
                                      feedback, subject to eligibility
                                      rules.

  Notifications                       Receive relevant PG, enquiry,
                                      booking and chat updates.
  -----------------------------------------------------------------------

### 🏢 PG Owner Application

-   Register and maintain an owner profile.
-   Create PG accommodation listings.
-   Add rent range, location, gender preference, sharing, food and
    facilities.
-   Upload PG photographs.
-   Edit and manage owned listings.
-   Receive and respond to booking enquiries.
-   Chat with users who contact the owner about a listing.
-   Receive relevant push notifications.
-   View aggregate favourite information without exposing users' private
    identities.

### 🔔 Engagement Features

-   **New PG alerts:** notify registered users when a new listing is
    published, where configured.
-   **Enquiry alerts:** notify the relevant PG owner when an enquiry is
    submitted.
-   **Booking updates:** inform users about enquiry status changes.
-   **Chat alerts:** notify the recipient about new messages.
-   **Daily quote:** scheduled motivational quote delivery, configured
    for 8:00 AM Asia/Kolkata.
-   **Android home-screen widget:** displays the cached daily quote and
    can open the application.

------------------------------------------------------------------------

## 🧰 Technology Stack

### Frontend

  Technology          Usage
  ------------------- ------------------------------------
  Flutter             Cross-platform mobile UI
  Dart                Application programming language
  Material Design     UI components and design system
  Provider            State management
  MapLibre            Interactive map rendering
  Geolocator          Device location access
  SharedPreferences   Local preference and quote caching
  Kotlin              Android-native widget integration

### Backend

  Technology      Usage
  --------------- --------------------------------------------------------
  Node.js         Server-side JavaScript runtime
  Express.js      REST API framework
  JavaScript      Backend implementation
  Mongoose        MongoDB schema and query modelling
  MongoDB Atlas   Cloud database
  JWT             Protected API authentication
  bcrypt          Password hashing where password authentication is used
  Socket.IO       Real-time chat events
  Multer          Multipart file upload handling
  Node-Cron       Scheduled background jobs

### Cloud and External Services

  Service                    Usage
  -------------------------- -----------------------------------
  Firebase Authentication    Google authentication integration
  Firebase Cloud Messaging   Push notifications
  Firebase Admin SDK         Server-side FCM delivery
  Cloudinary                 PG image storage and delivery
  Render                     Backend hosting
  OpenFreeMap                Map style/tile resources
  GitHub                     Source code and version control

------------------------------------------------------------------------

## 🏗️ System Architecture

``` mermaid
flowchart TB
    U[User] --> APP[Flutter Mobile Application]
    O[PG Owner] --> APP

    APP -->|HTTPS REST API| API[Node.js + Express Backend]
    APP <-->|Real-time events| CHAT[Socket.IO]

    API --> DB[(MongoDB Atlas)]
    API --> FCM[Firebase Admin / FCM]
    API --> IMG[Cloudinary]
    APP --> AUTH[Firebase Authentication]
    APP --> MAP[MapLibre + OpenFreeMap]

    CHAT --> DB
    FCM --> APP
```

### Request Flow

1.  A user or PG owner interacts with the Flutter application.
2.  The app sends an authenticated request to the Express backend.
3.  Backend middleware validates the request, token and role.
4.  Controllers and services apply the application rules.
5.  Mongoose reads or updates MongoDB documents.
6.  The backend returns the response to Flutter.
7.  Firebase Cloud Messaging sends relevant push notifications.
8.  Socket.IO supports real-time chat communication.

## 🔄 Main Workflows

### 1. User Registration and Login

``` mermaid
flowchart TD
    A[Open PG Finder] --> B{Choose Login or Signup}
    B --> C[Authenticate]
    C --> D{Account exists?}
    D -->|Yes| E[Identify account role]
    D -->|No| F[Complete required profile]
    F --> G[Save account]
    G --> E
    E --> H{Role}
    H -->|User| I[User Dashboard]
    H -->|PG Owner| J[Owner Dashboard]
```

### 2. PG Enquiry

``` mermaid
sequenceDiagram
    actor User
    participant App as Flutter App
    participant API as Express API
    participant DB as MongoDB
    participant FCM as Firebase FCM
    actor Owner as PG Owner

    User->>App: Submit enquiry
    App->>API: Send authenticated enquiry
    API->>DB: Validate and save enquiry
    DB-->>API: Enquiry created
    API->>FCM: Notify relevant owner
    FCM-->>Owner: New enquiry alert
    API-->>App: Enquiry response
    Owner->>App: Accept or reject
    App->>API: Update enquiry status
    API->>DB: Save status
    API->>FCM: Notify user
```

### 3. Chat

``` mermaid
flowchart LR
    U[User] --> S[Socket.IO Server]
    S --> V{Authorized conversation participant?}
    V -->|Yes| M[Store message]
    M --> O[Deliver to PG Owner]
    V -->|No| X[Reject operation]
    O --> N[Recipient notification when appropriate]
```

------------------------------------------------------------------------

## 🗂️ Main Application Modules

  -----------------------------------------------------------------------
  Module                              Responsibility
  ----------------------------------- -----------------------------------
  Authentication                      Registration, login, role detection
                                      and session handling

  User Profile                        User and student/employee profile
                                      information

  Owner Profile                       Owner account information

  PG Management                       Create, update and manage
                                      accommodation listings

  Discovery                           Nearby and general PG listing
                                      retrieval

  Search & Filters                    Rent, food, AC, gender and sharing
                                      filters

  Favourites                          Save and remove preferred listings

  Comparison                          Compare multiple PG options

  Booking / Enquiry                   Submit and manage accommodation
                                      enquiries

  Chat                                User--Owner conversations and
                                      messages

  Reviews                             Ratings and written feedback

  Notifications                       FCM alerts and notification records

  Daily Quote                         Scheduled quote selection and
                                      delivery

  Android Widget                      Home-screen quote display

  Image Management                    Upload and serve PG photographs
  -----------------------------------------------------------------------

## 🧾 Data Model Overview

The backend uses MongoDB with Mongoose models. The main data entities
include:

-   **User:** account identity, role and profile.
-   **PG Owner:** owner profile and account information.
-   **PG:** accommodation details, rent, facilities, location and image
    references.
-   **Favourite:** relationship between a user and a saved PG.
-   **Review:** PG, reviewer, rating and comment.
-   **Booking / Enquiry:** PG, user, owner, move-in details and status.
-   **Conversation:** PG context and authorized participants.
-   **Message:** conversation, sender, content and timestamps.
-   **Notification:** recipient, notification type and read state.
-   **Device Token:** registered FCM device token and platform details.
-   **Daily Notification Log:** date key and scheduled delivery
    metadata.

``` mermaid
erDiagram
    OWNER ||--o{ PG : manages
    USER ||--o{ FAVOURITE : saves
    PG ||--o{ FAVOURITE : receives
    USER ||--o{ REVIEW : writes
    PG ||--o{ REVIEW : has
    USER ||--o{ ENQUIRY : submits
    OWNER ||--o{ ENQUIRY : receives
    PG ||--o{ ENQUIRY : concerns
    CONVERSATION ||--o{ MESSAGE : contains
```

*Conceptual relationship diagram. Actual MongoDB references and
collection names should be checked against the current schemas.*

------------------------------------------------------------------------

## 🚀 Getting Started

### Prerequisites

Install the following tools before running the project:

-   Flutter SDK and Dart SDK
-   Android Studio or Visual Studio Code
-   Android SDK and an Android device/emulator
-   Node.js and npm
-   MongoDB Atlas account or a MongoDB instance
-   Firebase project
-   Cloudinary account

### 1. Clone the Repository

``` bash
git clone https://github.com/jestinkm/pg_finder.git
cd pg_finder
```

### 2. Backend Setup

``` bash
cd backend
npm install
```

Configure the backend environment variables using the variable names
expected by the project. Common configuration categories include:

``` env
PORT=5000
MONGO_URI=your_mongodb_connection_string
JWT_SECRET=your_long_random_secret
```

Also configure the Firebase Admin credentials, Cloudinary credentials,
and any other variables required by the backend.

> Do not commit `.env` files, service-account JSON files, private keys
> or production credentials to GitHub. Use your hosting provider's
> environment-variable settings for deployment.

Start the backend using the script defined in `backend/package.json`.
For example, if the project defines a `dev` script:

``` bash
npm run dev
```

### 3. Flutter Setup

Open another terminal:

``` bash
cd frontend
flutter pub get
```

Ensure the required Firebase Android configuration file is placed at:

``` text
frontend/android/app/google-services.json
```

The Firebase Android app registration must use the application ID
configured by the project. Google Sign-In also requires the relevant
debug/release signing certificate fingerprints to be registered in
Firebase.

Run on a connected Android device:

``` bash
flutter devices
flutter run
```

To run on a particular device:

``` bash
flutter run -d DEVICE_ID
```

### 4. Build Android Release

``` bash
cd frontend
flutter build apk --release
```

To generate ABI-specific APKs:

``` bash
flutter build apk --release --split-per-abi
```

For Google Play distribution:

``` bash
flutter build appbundle --release
```

A release build requires correct production API configuration, Firebase
setup and Android signing configuration.

------------------------------------------------------------------------

## ⚙️ Configuration Checklist

Before running the full application, confirm:

-   [ ] MongoDB connection string is configured.
-   [ ] JWT secret is configured securely.
-   [ ] Firebase project and Android app registration are correct.
-   [ ] Debug SHA-1/SHA-256 fingerprints are registered for local Google
    Sign-In.
-   [ ] Release signing fingerprints are registered for release
    authentication.
-   [ ] Cloudinary credentials are configured on the backend.
-   [ ] FCM device-token registration is enabled.
-   [ ] Production API base URL is correct in the app configuration.
-   [ ] Render environment variables are configured.
-   [ ] Daily quote scheduler settings and timezone are configured.
-   [ ] Android notification permission is handled.
-   [ ] Map style/tile service is reachable.

## 🔐 Security Notes

-   Store passwords as secure hashes; never store plaintext passwords.
-   Validate JWTs and roles on protected backend routes.
-   Verify PG ownership before allowing listing updates.
-   Verify conversation membership before returning or accepting chat
    messages.
-   Do not trust client-supplied sender IDs.
-   Do not expose private user details through owner-facing screens or
    notification payloads.
-   Validate uploaded file types, sizes and ownership.
-   Keep credentials and signing files out of source control.

## 📸 Screenshots

Add real screenshots from the current application in this section.
Suggested files:

``` text
docs/
├── screenshots/
│   ├── login.png
│   ├── user-dashboard.png
│   ├── owner-dashboard.png
│   ├── pg-listings.png
│   ├── pg-details.png
│   ├── map-view.png
│   ├── favourites.png
│   ├── comparison.png
│   ├── enquiry.png
│   ├── chat.png
│   ├── reviews.png
│   ├── notifications.png
│   └── quote-widget.png
└── architecture/
    └── system-architecture.png
```

Then embed them in this README, for example:

``` markdown
![User Dashboard](docs/screenshots/user-dashboard.png)
```

You can also add a short demo GIF or video link showing the main User
and Owner workflows. Use a real recording of the application rather than
a placeholder image.

## 🛣️ Future Enhancements

-   AI-based PG recommendations.
-   Verified owner and property badges.
-   Live bed/room availability management.
-   Online rent and booking payments.
-   Digital rental agreements.
-   Owner analytics dashboard.
-   Multilingual interface.
-   Fraudulent or duplicate listing detection.
-   iOS widget and platform enhancements.

## 👨‍💻 Project Information

  ------------------------------------------------------------------------------------------------------------
  Item                                Details
  ----------------------------------- ------------------------------------------------------------------------
  Project                             PG Finder

  Developer                           Jestin M K

  Department                          Computer Science and Engineering

  Institution                         K.S.R. Institute of Engineering and Technology

  Frontend                            Flutter / Dart

  Backend                             Node.js / Express.js

  Database                            MongoDB Atlas

  Repository                          [github.com/jestinkm/pg_finder](https://github.com/jestinkm/pg_finder)
  ------------------------------------------------------------------------------------------------------------

## 🤝 Contribution

Contributions and suggestions are welcome.

1.  Fork the repository.
2.  Create a feature branch.
3.  Make focused changes.
4.  Commit your changes with a clear message.
5.  Open a pull request describing the change.

## 📄 License

Add the license selected for this project before distributing or
accepting external contributions. If no license file exists, the
repository should not be assumed to be open source.

------------------------------------------------------------------------

::: {align="center"}
### 🏠 PG Finder

**Find a place. Feel at home.**

Made with Flutter, Dart and ❤️
:::
