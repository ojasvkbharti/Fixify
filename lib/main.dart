import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'firebase_options.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;


// Main App Screen Config and Layout
void main() async {
  // Ensures Flutter framework is ready for platform-specific interactions
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with the platform-specific options
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Running root app widget
  runApp(
    FixifyApp(),
  );
}

// Theme DEF
class AppColors {
  //Background`
  static const Color background = Color(0xFF0F1115);
  static const Color surface = Color(0xFF1C1F26);

  //Accent
  static const Color accentBlue = Color(0xFF00D1FF);
  static const Color accentOrange = Color(0xFFFF9D00);
  static const Color successGreen = Color(0xFF00C9B7);
  static const Color errorRed = Color(0xFFE94057);

  // Highlights
  static const List<Color> cyanGradient = [
    Color(0xFF00C9B7),
    Color(0xFF00A396),
  ];

  static const List<Color> orangeGradient = [
    Color(0xFFF27121),
    Color(0xFFE94057),
  ];

  static const List<Color> purpleGradient = [
    Color(0xFF8A2387),
    Color(0xFFE94057),
  ];

  static const List<Color> blueGradient = [
    Color(0xFF12c2e9),
    Color(0xFFc471ed),
  ];

  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSurface = Colors.white;
  static const Color lightTextPrimary = Color(0xFF1E293B);
  static const Color lightTextSecondary = Color(0xFF64748B);
  static const Color lightaccentblue = Color(0xFF4361EE);
  static const Color lighttextbox = Color(0xFFEEEEEE);

}

class FixifyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fixify Professional Services',
      theme: ThemeData.light().copyWith(
        scaffoldBackgroundColor: AppColors.lightBackground,
        primaryColor: AppColors.lightaccentblue,
        colorScheme: ColorScheme.light(
          primary: AppColors.lightaccentblue,
          secondary: AppColors.accentOrange,
          surface: AppColors.lightSurface,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: AppColors.lightTextPrimary),
          titleTextStyle: TextStyle(
            color: AppColors.lightTextPrimary,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ),
      // Dark Theme Definition (Keep your existing colors):
      darkTheme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppColors.background,
        primaryColor: AppColors.accentBlue,
        colorScheme: ColorScheme.dark(
          primary: AppColors.accentBlue,
          secondary: AppColors.accentOrange,
          surface: AppColors.surface,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ),
      themeMode: ThemeMode.system,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // if there is any activity then check if has been logged in
          if (snapshot.hasData) {
            return AuthWrapper(user: snapshot.data!);
          }
          // if there is no pre logged in activity then automatically go to login page
          return LoginPage();
        },
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  final User user;
  AuthWrapper({required this.user});

  @override
  _AuthWrapperState createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  Future<String?> _getLiveCity() async {
    try {
      // 1. Check if service is enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return "Location Disabled";

      // 2. Check and request permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return "Permission Denied";
      }

      if (permission == LocationPermission.deniedForever) return "Permission Permanently Denied";

      // 3. Get position and city
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low, // 'low' is much faster for just finding a city
      ).timeout(const Duration(seconds: 5), onTimeout: () {
        throw 'Location Timeout';
      });
      List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude, position.longitude);
      return placemarks[0].locality;
    } catch (e) {
      print("Location Error: $e");
      return "Error";
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _getLiveCity(),
      builder: (context, locationSnap) {
        if (locationSnap.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(
              child: Center(
                child: CircularProgressIndicator(color: Colors.blue,),),



            ),
          );
        }

        final String liveLocation = locationSnap.data ?? "Unknown";

        // identify role by email prefix
        bool isCustomer = !(widget.user.email?.startsWith('pro_') ?? false);
        String targetCollection = isCustomer ? 'users' : 'providers';

        return FutureBuilder<QuerySnapshot>(
          future: FirebaseFirestore.instance
              .collection(targetCollection)
              .where('username', isEqualTo: widget.user.displayName ?? "")
              .limit(1)
              .get(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Scaffold(
                body: Center(
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.blue,),),
                ),
              );
            }

            if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
              var doc = snapshot.data!.docs.first;

              // update location
              doc.reference.update({'location': liveLocation});

              if (isCustomer) {
                return HomePage(
                  username: doc['username'],
                  userLocation: liveLocation,
                );
              } else {
                return ProviderHome(username: doc['username']);
              }
            }

            // If not found go to logimn
            return LoginPage();
          },
        );
      },
    );
  }
}

// Login Page
class LoginPage extends StatefulWidget {
  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Input Controllers for managing user data
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  // State Management for UI Toggles
  bool isCustomerMode = true;
  bool isLoggingIn = false;

  Future<String?> _getCurrentCity() async {
    bool serviceEnabled;
    LocationPermission permission;
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return null;
    }
    if (permission == LocationPermission.deniedForever) return null;
    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high
      );
      List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude, position.longitude
      );
      return placemarks[0].locality;
    } catch (e) {
      return null;
    }
  }
  void _executeLoginLogic() async {

    setState(() {
      isLoggingIn = true;
    });

    final String usernameStr = _userController.text.trim();
    final String passwordStr = _passController.text.trim();

    // Spl. case: ADMIN
    if (usernameStr == "ADMIN" && passwordStr == "AdMiN") {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => AdminHomePage(),// takes to admin page
        ),
      );
      return;
    }

    // Selecting the database based on selected role of person
    String userDatabasePath = isCustomerMode ? "users" : "providers";

    try {
      // to retrieve user profile from Firestore
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection(userDatabasePath)
          .doc(usernameStr)
          .get();

      if (userDoc.exists) {
        Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;

        // Password Check
        if (userData['password'] == passwordStr) {
          try {
            String firebaseEmail;
            if (isCustomerMode) {
              // if user == given email
              firebaseEmail = userData['email'];}
            else {
              // if pro == generated email
              firebaseEmail = "pro_${usernameStr.toLowerCase()}@fixify.com";}
            // sign in to firebase auth to create the persistentious session
            UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(email: firebaseEmail, password: passwordStr,);
            await userCredential.user?.updateDisplayName(usernameStr);

          String? gpsCity = await _getCurrentCity();
          String storedCity = isCustomerMode ? (userData['address'] ?? 'Unknown') : (userData['city'] ?? 'Unknown');
          String finalLocation = gpsCity ?? storedCity;

          if (isCustomerMode) {
            // Creating a copy in active users
            await FirebaseFirestore.instance
                .collection("active_users")
                .doc(usernameStr)
                .set({
              'username': usernameStr,
              'location': finalLocation,
              'phone': userData['phone'],
              'login_time': FieldValue.serverTimestamp(),
            });



            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => HomePage(
                  username: usernameStr,
                  userLocation: finalLocation,
                ),
              ),
            );
          } else {
            //Verification Status of provider
            bool isVerified = userData['verified'] ?? false;

            if (isVerified) {
              // Creating a copy in active users
              await FirebaseFirestore.instance
                  .collection("active_providers")
                  .doc(usernameStr)
                  .set({
                'username': usernameStr,
                'service': userData['service'],
                'location': finalLocation,
                'phone': userData['phone'],
                'trust_score': userData['trust_score'] ?? 5.0,
                'services_done': userData['services_done'] ?? 0,
              });

              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => ProviderHome(
                    username: usernameStr,
                  ),
                ),
              );
            } else {
              // transfer to waiting screen for unverified people
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => WaitingVerificationPage(
                    username: usernameStr,
                  ),
                ),
              );
            }
          }
          } catch (authError) {
            _triggerErrorMessage("Auth Failed", "Session could not be created: ${authError.toString()}");
          }
        } else {
          _triggerErrorMessage("Invalid Password", "The credentials provided do not match our records.");
        }
      } else {
        _triggerErrorMessage("User Not Found", "No account exists under this username in our database.");
      }
    } catch (error) {
      _triggerErrorMessage("System Error", "Connection failed: ${error.toString()}");
    } finally {

      if (mounted) {setState(() {isLoggingIn = false;});
      }
    }
  }

  // to display stylized alerts for auth errors
  void _triggerErrorMessage(String title, String body) {

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox: AppColors.surface,
        title: Text(title, style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        content: Text(body, style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("OK", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).brightness == Brightness.light
                  ? AppColors.lightBackground
                  : AppColors.background,
              Theme.of(context).scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 60),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "FIXIFY",
                      style: TextStyle(
                        fontSize: 50,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4,
                        color: Theme.of(context).textTheme.headlineLarge?.color,
                      ),
                    ),
                    SizedBox(width: 15),
                    Icon(
                      Icons.build_outlined,
                      size: 55,
                      color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue,
                    ),
                  ],
                ),

                SizedBox(height: 10),

                Text(
                  "PREMIUM HOME SOLUTIONS",
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.light
                        ? AppColors.lightTextSecondary
                        : Colors.white30,
                    fontSize: 12,
                    letterSpacing: 3,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                SizedBox(height: 60),

                // Role selector thing
                Container(
                  height: 55,
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox: AppColors.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                        color: Theme.of(context).brightness == Brightness.light
                            ? Colors.black12
                            : Colors.transparent
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => isCustomerMode = true),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isCustomerMode
                                  ? (Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              "CUSTOMER",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isCustomerMode
                                    ? (Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black)
                                    : (Theme.of(context).brightness == Brightness.light ? AppColors.lightTextPrimary : Colors.white60),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => isCustomerMode = false),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: !isCustomerMode
                                  ? (Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              "PROVIDER",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: !isCustomerMode
                                    ? (Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black)
                                    : (Theme.of(context).brightness == Brightness.light ? AppColors.lightTextPrimary : Colors.white60),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 40),

                // Input Username
                TextField(
                  controller: _userController,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                  decoration: InputDecoration(
                    hintText: "Enter Username",
                    hintStyle: TextStyle(
                        color: Theme.of(context).brightness == Brightness.light ? Colors.black38 : Colors.white24),
                    prefixIcon: Icon(
                        Icons.person_pin,
                        color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue
                    ),
                    filled: true,
                    fillColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox : AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                SizedBox(height: 20),

                // Iput Password
                TextField(
                  controller: _passController,
                  obscureText: true,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                  decoration: InputDecoration(
                    hintText: "Enter Password",
                    hintStyle: TextStyle(
                        color: Theme.of(context).brightness == Brightness.light ? Colors.black38 : Colors.white24),
                    prefixIcon: Icon(
                        Icons.person_pin,
                        color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue
                    ),
                    filled: true,
                    fillColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox : AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                SizedBox(height: 50),

                // Button (Loading/Submit)
                if (isLoggingIn)
                  CircularProgressIndicator(color: Theme.of(context).brightness == Brightness.light
                      ? AppColors.lightaccentblue
                      : AppColors.accentBlue,)
                else
                  ElevatedButton(
                    onPressed: _executeLoginLogic,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue,
                      foregroundColor: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black,
                      minimumSize: Size(double.infinity, 65),
                      elevation: 15,
                      shadowColor: (Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue).withOpacity(0.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      "LOGIN TO DASHBOARD",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),

                SizedBox(height: 25),

                // text link that redirects user to create account page
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CreateAccountPage(),
                      ),
                    );
                  },
                  child: Text(
                    "New to Fixify? Register Here",
                    style: TextStyle(
                      color: (Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue).withOpacity(0.7),
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),

                SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


// Customer Home page
class HomePage extends StatefulWidget {
  final String username;
  final String userLocation;

  HomePage({
    required this.username,
    required this.userLocation,
  });

  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {

  //Category Selection buttons
  Widget _buildVibrantCategoryCard({
    required String label,
    required IconData icon,
    required List<Color> gradientColors,
    required VoidCallback action,
  }) {
    return GestureDetector(
      onTap: action,
      child: Container(
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: gradientColors[0].withOpacity(0.3),
              blurRadius: 20,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 45,
              color: Colors.white,
            ),
            SizedBox(height: 15),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showConfirmationDialog(BuildContext context, VoidCallback onSuccess) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox: AppColors.surface,
        title: Text("Logout", style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        content: Text("Are you sure you want to go offline?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("CANCEL"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx); // Close pop-up
              onSuccess(); // Executes our  Firestore logic
            },
            child: Text("LOGOUT", style: TextStyle(color: AppColors.errorRed)),
          ),
        ],
      ),
    );
  }

  //Session management on logout
  void _performCustomerLogout() async {

    // Remove user from active users
    await FirebaseFirestore.instance
        .collection('active_users')
        .doc(widget.username)
        .delete();

    await FirebaseAuth.instance.signOut();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (c) => LoginPage()),
    );
  }
  


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("HELLO, ${widget.username.toUpperCase()}"),
        actions: [
          IconButton(
            icon: Icon(Icons.logout, color: Theme.of(context).brightness == Brightness.light ? const Color(0xFF003366) : Colors.white),
            onPressed: () => _showConfirmationDialog(context, _performCustomerLogout),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 20),

            // LOCATION CONTEXT
            Row(
              children: [
                Icon(Icons.location_on, color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue, size: 18),
                SizedBox(width: 8),
                Text(
                  "Operating in: ${widget.userLocation}",
                  style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black87 : Colors.white54, fontSize: 14),
                ),
              ],
            ),

            SizedBox(height: 30),

            // Searchbox
            TextField(
              style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black : Colors.white),
              decoration: InputDecoration(
                hintText: "What needs fixing today?",
                hintStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black38 : Colors.white24),
                prefixIcon: Icon(Icons.search_rounded, color: Theme.of(context).brightness == Brightness.light ? Color(0xFF4361EE) : AppColors.accentBlue),
                filled: true,
                fillColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox : AppColors.surface,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue.withOpacity(0.5)),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
              ),
              onSubmitted: (query) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) => ListPage(query: query, user: widget.username,userLocation: widget.userLocation),
                  ),
                );
              },
            ),

            SizedBox(height: 40),

            // Categories box
            Text(
              "POPULAR SERVICES",
              style: TextStyle(
                letterSpacing: 2,
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white38,
              ),
            ),

            SizedBox(height: 20),

            GridView.count(
              shrinkWrap: true,
              physics: NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 20,
              mainAxisSpacing: 20,
              childAspectRatio: 1.1,
              children: [
                _buildVibrantCategoryCard(
                  label: "Electricians",
                  icon: Icons.lightbulb_outline,
                  gradientColors: AppColors.cyanGradient,
                  action: () => Navigator.push(context, MaterialPageRoute(builder: (c) => ListPage(query: "Electrician", user: widget.username, userLocation: widget.userLocation,))),
                ),
                _buildVibrantCategoryCard(
                  label: "Carpenters",
                  icon: Icons.handyman_outlined,
                  gradientColors: AppColors.orangeGradient,
                  action: () => Navigator.push(context, MaterialPageRoute(builder: (c) => ListPage(query: "Carpenter", user: widget.username, userLocation: widget.userLocation,))),
                ),
                _buildVibrantCategoryCard(
                  label: "Plumbers",
                  icon: Icons.water_drop_outlined,
                  gradientColors: AppColors.purpleGradient,
                  action: () => Navigator.push(context, MaterialPageRoute(builder: (c) => ListPage(query: "Plumber", user: widget.username, userLocation: widget.userLocation,))),
                ),
                _buildVibrantCategoryCard(
                  label: "Mechanics",
                  icon: Icons.settings_suggest_outlined,
                  gradientColors: AppColors.blueGradient,
                  action: () => Navigator.push(context, MaterialPageRoute(builder: (c) => ListPage(query: "Mechanic", user: widget.username, userLocation: widget.userLocation,))),
                ),
              ],
            ),

            SizedBox(height: 40),

            // Booking Status
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .where('customer', isEqualTo: widget.username)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return SizedBox.shrink();
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "CURRENT BOOKINGS",
                      style: TextStyle(
                        letterSpacing: 2,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white38,
                      ),
                    ),
                    SizedBox(height: 15),
                    ...snapshot.data!.docs.map((jobDoc) {
                      var job = jobDoc.data() as Map<String, dynamic>;
                      bool isWorking = job['status'] == 'progress';

                      return Container(
                        margin: EdgeInsets.only(bottom: 15),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                          border: Border.all(
                            color: isWorking ? AppColors.accentBlue.withOpacity(0.5) : (Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue :Colors.transparent ),
                            width: 2,
                          ),
                        ),
                        child: ListTile(
                          title: Text("${job['provider']} (${job['service']})", style: TextStyle(color: Theme.of(context).textTheme.titleMedium?.color)),
                          subtitle: Text(isWorking ? "Status: Working..." : "Status: Request Sent", style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7))),
                          trailing: Icon(Icons.arrow_forward_ios, size: 16, color: Theme.of(context).iconTheme.color),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (c) => WorkingWindow(
                                pName: job['provider'],
                                user: widget.username,
                                service: job['service'],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ],
                );
              },
            ),

            SizedBox(height: 100),
          ],
        ),
      ),
      //Footer
      bottomNavigationBar: Container(
        height: 50,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 0.5),
          ),
        ),
        child: Center(
          child: Text(
            "Fixify. \nBuilt on trust, Powered by you.",
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.light ? Colors.black26 : Colors.white24.withOpacity(0.3),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

// Provider Verification Screen

class WaitingVerificationPage extends StatelessWidget {
  final String username;
  WaitingVerificationPage({required this.username});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.verified_user_outlined, size: 100, color: Theme.of(context).brightness == Brightness.light ? const Color(0xFFE65100) : AppColors.accentOrange,),
              SizedBox(height: 30),
              Text(
                "VERIFICATION PENDING",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).brightness == Brightness.light ? const Color(0xFF1E293B) : Colors.white,),
              ),
              SizedBox(height: 20),
              Text(
                "Hello $username, your professional credentials are being reviewed by the Fixify trust team. You will be able to access the dashboard once verified. Please await for a call from our support team.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white54, height: 1.5),
              ),
              SizedBox(height: 50),
              ElevatedButton(
                onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => LoginPage())),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text("Back to Login"),
              )
            ],
          ),
        ),
      ),
    );
  }
}


// Provider homepage
class ProviderHome extends StatefulWidget {
  final String username;
  ProviderHome({required this.username});

  @override
  _ProviderHomeState createState() => _ProviderHomeState();
}

class _ProviderHomeState extends State<ProviderHome> {

  void _showCustomConfirmation({
    required String title,
    required String message,
    required String confirmBtnText,
    required String cancelBtnText,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox: AppColors.surface,
          title: Text(title, style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          content: Text(message, style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context), // Closes dialog
              child: Text(cancelBtnText, style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white60)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Closes dialog
                onConfirm(); // Executes logout logic
              },
              child: Text(confirmBtnText, style: TextStyle(color: AppColors.errorRed)),
            ),
          ],
        );
      },
    );
  }
  //Session management on logout
  void _performProviderLogout() async {
    //Remove provider from the active providers
    await FirebaseFirestore.instance
        .collection('active_providers')
        .doc(widget.username)
        .delete();

    await FirebaseAuth.instance.signOut();
    //link to login page
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (c) => LoginPage()),
    );
  }

  //Function for Google maps thing
  Future<void> _openMap(String address) async {
    // Encodes the address for a URL
    final String googleMapsUrl = "https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}";

    if (await canLaunchUrl(Uri.parse(googleMapsUrl))) {
      await launchUrl(Uri.parse(googleMapsUrl), mode: LaunchMode.externalApplication);
    } else {
      throw 'Could not launch $googleMapsUrl';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("PROVIDER HUB"),
        actions: [
          IconButton(
            icon: Icon(Icons.logout,color: Theme.of(context).brightness == Brightness.light ? const Color(0xFF003366) : Colors.white),
            onPressed: () {
              _showCustomConfirmation(
                title: "Logout",
                message: "Are you sure you want to offline? You won't receive new requests.",
                confirmBtnText: "LOGOUT",
                cancelBtnText: "STAY ONLINE",
                onConfirm: _performProviderLogout,
              );
            },
          )
        ],
      ),
      body: Column(
        children: [
          // Provider profile
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('providers').doc(widget.username).snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) return LinearProgressIndicator();
              var pData = snap.data!.data() as Map<String, dynamic>;

              return Container(
                width: double.infinity,
                padding: EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox: AppColors.surface,
                  border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1))),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: Theme.of(context).primaryColor,
                      child: Text(widget.username[0].toUpperCase(), style: TextStyle(fontSize: 35, color: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black, fontWeight: FontWeight.bold)),
                    ),
                    SizedBox(width: 25),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.username, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Theme.of(context).textTheme.bodyLarge?.color)),
                        Text("${pData['service']} Expert", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue)),
                        SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.star, color: AppColors.accentOrange, size: 16),
                            SizedBox(width: 5),
                            Text("${pData['trust_score']} Trust Score", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue)),
                            SizedBox(width: 15),
                            Icon(Icons.check_circle_outline, color: Theme.of(context).brightness == Brightness.light ?Color(0xFF11D628):AppColors.successGreen, size: 16),
                            SizedBox(width: 5),
                            Text("${pData['services_done'] ?? 0} Jobs Done", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue)),
                          ],
                        ),
                      ],
                    )
                  ],
                ),
              );
            },
          ),

          // Job list showing page and service requests
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('jobs')
                  .where('provider', isEqualTo: widget.username)
                  .snapshots(),
              builder: (ctx, jobSnap) {
                if (!jobSnap.hasData || jobSnap.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.assignment_outlined, size: 60, color: Theme.of(context).disabledColor.withOpacity(0.1)),
                        SizedBox(height: 20),
                        Text("No active service requests", style: TextStyle(color: Theme.of(context).disabledColor)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: EdgeInsets.all(20),
                  itemCount: jobSnap.data!.docs.length,
                  itemBuilder: (c, i) {
                    var jobDoc = jobSnap.data!.docs[i];
                    var jobData = jobDoc.data() as Map<String, dynamic>;
                    bool isProcessing = jobData['status'] == 'progress';

                    return Card(
                      color: Theme.of(context).brightness == Brightness.light ? Colors.white70: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: BorderSide(color: isProcessing ? (Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue:AppColors.accentBlue) : Colors.transparent),
                      ),
                      margin: EdgeInsets.only(bottom: 15),
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("CUSTOMER: ${jobData['customer']}", style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).textTheme.titleMedium?.color)),
                            SizedBox(height: 10),
                            GestureDetector(
                              onTap: () async {
                                String? phoneNumber = jobData['customer_phone'];
                                if (phoneNumber != null && phoneNumber.isNotEmpty && phoneNumber != 'Not provided') {
                                  final Uri telLaunch = Uri(scheme: 'tel', path: phoneNumber.toString().replaceAll(RegExp(r'\s+'), ''),);
                                  if (await canLaunchUrl(telLaunch)) {
                                    await launchUrl(telLaunch);
                                  }
                                }
                              },
                              child: Row(
                                children: [
                                  Icon(Icons.phone, size: 14, color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue:AppColors.accentBlue),
                                  SizedBox(width: 5),
                                  Text("PHONE: ${jobData['customer_phone'] ?? 'Not provided'}",
                                    style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue:AppColors.accentBlue, fontSize: 13, decoration: jobData['customer_phone'] != null ? TextDecoration.underline : TextDecoration.none,),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 10),
                            Text("Details: ${jobData['desc']}", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black45 :Colors.white60)),
                            SizedBox(height: 25),
                            if (!isProcessing) ...[
                              Row(
                                children:[
                                  Expanded(
                                    child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor, minimumSize: Size(0, 50),),
                                    onPressed: () {
                                      _showCustomConfirmation(
                                        title: "Accept Job?",
                                        message: "Do you want to accept this request and start the service?",
                                        confirmBtnText: "ACCEPT",
                                        cancelBtnText: "BACK",
                                        onConfirm: () {
                                          jobDoc.reference.update({'status': 'progress'});
                                        },
                                      );
                                    },
                                    child: Text("ACCEPT", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black)),
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.errorRed,minimumSize: Size(0, 50),),
                                    onPressed: () {
                                      _showCustomConfirmation(
                                        title: "Decline Request?",
                                        message: "Are you sure? This request will be permanently removed.",
                                        confirmBtnText: "REJECT",
                                        cancelBtnText: "KEEP",
                                        onConfirm: () async {
                                          await jobDoc.reference.update({'status': 'declined'});
                                          await Future.delayed(Duration(seconds: 2));
                                          await jobDoc.reference.delete();
                                        },
                                      );
                                    },
                                    child: Text("REJECT", style: TextStyle(color: Colors.white)),
                                    ),
                                  ),
                                ],
                              ),
                           ] else
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      icon: Icon(Icons.directions, color: Theme.of(context).brightness == Brightness.light ? Colors.white70 : Colors.black, size: 20),
                                      label: Text("LOCATION", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.white70 : Colors.black, fontSize: 13)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue:AppColors.successGreen,
                                        minimumSize: Size(0, 50),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      onPressed: () {
                                        String destination = jobData['customer_location'] ?? jobData['city'] ?? "Unknown";
                                        _openMap(destination);
                                      },
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Container(
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox : AppColors.accentBlue.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue.withOpacity(0.3)),
                                      ),
                                      child: Center(
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 12,
                                              height: 12,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue),
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            Text(
                                              "FIXING",
                                              style: TextStyle(
                                                  color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}


// Searchbox result showing page
class ListPage extends StatelessWidget {
  final String query;
  final String user;
  final String userLocation;

  ListPage({
    required this.query,
    required this.user,
    required this.userLocation,
  });

  // Fetching data from geoapify API
  Future<List<Map<String, dynamic>>> fetchWebProviders() async {
    const String apiKey = "5a09ce83c02248d987c8c892a9b5b546";

    try {
      print("Starting Web Search for: $query in $userLocation");

      final geoUrl = Uri.parse(
          "https://api.geoapify.com/v1/geocode/search?text=${Uri.encodeComponent(userLocation)}&apiKey=$apiKey");

      final geoRes = await http.get(geoUrl);
      if (geoRes.statusCode == 200) {
        final geoData = json.decode(geoRes.body);
        if (geoData['features'].isNotEmpty) {
          var lon = geoData['features'][0]['geometry']['coordinates'][0];
          var lat = geoData['features'][0]['geometry']['coordinates'][1];


          final String category = "service";
          final String filter = "circle:$lon,$lat,10000";
          final String bias = "proximity:$lon,$lat";

          final placesUrl = Uri.parse(
              "https://api.geoapify.com/v2/places?categories=$category&filter=$filter&bias=$bias&limit=20&apiKey=$apiKey");

          print("Requesting URL: $placesUrl");

          final placesRes = await http.get(placesUrl);
          print("Places API Status: ${placesRes.statusCode}");

          if (placesRes.statusCode == 200) {
            final data = json.decode(placesRes.body);
            return List<Map<String, dynamic>>.from(data['features'].map((f) => {
              'username': f['properties']['name'] ?? '${query} Professional',
              'location': f['properties']['city'] ?? userLocation,
              'service': query,
              'phone': f['properties']['datasource']['raw']['phone'] ?? f['properties']['contact']?['phone'] ??
                  'No Public Number',
              'lat': f['geometry']['coordinates'][1],
              'lon': f['geometry']['coordinates'][0],
              'trust_score': 5.0,
              'isVerified': false,
            }));
          } else {
            print("Places Error Body: ${placesRes.body}");
          }
        }
      }
    } catch (e) {
      print("API Error: $e");
    }
    return [];
  }

  Future<void> _openWebLocation(double lat, double lon) async {
    // to open shop/provider's location on the web
    final String googleUrl = "https://www.google.com/maps/search/?api=1&query=$lat,$lon";
    final Uri uri = Uri.parse(googleUrl);

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication,);
      } else {
        print("Could not launch $googleUrl");
      }
    } catch (e) {
      print("Error opening map: $e");
    }
  }

  // verified user from firebase+ unverified user from api
  Future<List<Map<String, dynamic>>> _getCombinedData(BuildContext context) async {
    // firebase info fetch
    var snapshot = await FirebaseFirestore.instance.collection('active_providers').get();
    final searchTerm = query.toLowerCase();

    var firebaseList = snapshot.docs.where((doc) {
      var data = doc.data();
      return data['username'].toString().toLowerCase().contains(searchTerm) ||
          data['service'].toString().toLowerCase().contains(searchTerm);
    }).map((doc) => {
      ...doc.data(),
      'isVerified': true,
      'phone': doc.data().containsKey('phone') ? doc['phone'] : 'N/A',
    }).toList();

    // fetch from Web
    var webList = await fetchWebProviders();

    //Verified + Web results
    return [...firebaseList, ...webList];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text("FINDING: ${query.toUpperCase()}"),
        backgroundColor: Theme.of(context).brightness == Brightness.light ? Colors.white : AppColors.surface,
        elevation: Theme.of(context).brightness == Brightness.light ? 1 : 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _getCombinedData(context),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: AppColors.accentBlue));
          }

          final providers = snapshot.data ?? [];

          if (providers.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_off, size: 80, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.4)),
                  SizedBox(height: 20),
                  Text("No matching professionals found.", style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.4))),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.all(20),
            itemCount: providers.length,
            itemBuilder: (context, index) {
              var provider = providers[index];
              bool isVerified = provider['isVerified'] ?? false;

              return Card(
                color: Theme.of(context).brightness == Brightness.light ?AppColors.lighttextbox :AppColors.surface,
                margin: EdgeInsets.only(bottom: 20),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15),
                  side: BorderSide(
                    color: Theme.of(context).brightness == Brightness.light ? Colors.black.withOpacity(0.05) : Colors.transparent
                ),),
                elevation: Theme.of(context).brightness == Brightness.light ? 2 : 0,
                child: Padding(
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 30,
                          backgroundColor: isVerified
                              ? AppColors.accentBlue.withOpacity(0.1)
                              : (Theme.of(context).brightness == Brightness.light ? Colors.grey[200] : Colors.white10),
                          child: Text(
                            provider['username'][0].toUpperCase(),
                            style: TextStyle(
                                color: isVerified ? AppColors.accentBlue : (Theme.of(context).brightness == Brightness.light ? Colors.grey[600] : Colors.white38),
                                fontSize: 24,
                                fontWeight: FontWeight.bold
                            ),
                          ),
                        ),
                        title: Text(
                          provider['username'],
                          style: TextStyle(color: Theme.of(context).textTheme.titleLarge?.color, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                isVerified
                                    ? "${provider['service']} • ${provider['location']}\n${provider['services_done'] ?? 0} Jobs Done"
                                    : "${provider['service']} • ${provider['location']}",
                                style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7))
                            ),
                            if (!isVerified)
                              Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Text(
                                    "Not Verified by Fixify",
                                    style: TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold)
                                ),
                              ),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.star, color: AppColors.accentOrange, size: 20),
                            Text(
                              (provider['trust_score'] ?? 0.0).toStringAsFixed(1),
                              style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black87 : Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                          height: 30,
                          color: Theme.of(context).brightness == Brightness.light ? Colors.grey[300] : Colors.white10
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                                isVerified ? "Experience Verified" : "Phone: ${provider['phone']}",
                                style: TextStyle(
                                    color: isVerified ? Colors.greenAccent : (Theme.of(context).brightness == Brightness.light ?AppColors.lightaccentblue:AppColors.accentBlue),
                                    fontSize: 12
                                )
                            ),
                          ),

                          // hire button only shows for your registered users
                          if (isVerified)
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Theme.of(context).primaryColor,
                                foregroundColor: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => _triggerHireDialog(context, provider['username'], provider['service']),
                              child: Text("REQUEST QUOTE"),
                            )
                          else
                            // Location button only for web search based providers/shops
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Source: Web Search",
                                      style: TextStyle(color: (Theme.of(context).brightness == Brightness.light? Colors.black45: AppColors.accentBlue).withOpacity(0.4), fontSize: 10)),
                                  TextButton.icon(
                                    onPressed: () {
                                      _openWebLocation(provider['lat'], provider['lon']);
                                    },
                                    icon: Icon(Icons.location_on, size: 16, color: Theme.of(context).brightness == Brightness.light? AppColors.lightaccentblue: AppColors.accentBlue),
                                    label: Text("VIEW ON MAP",
                                        style: TextStyle(color: Theme.of(context).brightness == Brightness.light? AppColors.lightaccentblue: AppColors.accentBlue, fontSize: 12)),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _triggerHireDialog(BuildContext context, String providerName, String serviceType) {
    final TextEditingController _messageController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.light? const Color(0xFFededed):AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
          left: 30, right: 30, top: 40,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "BOOKING REQUEST",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Theme.of(context).brightness == Brightness.light ? const Color(0xFF001352) : AppColors.accentBlue),
            ),
            SizedBox(height: 8),
            Text("Professional: $providerName", style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7))),
            SizedBox(height: 25),
            TextField(
              controller: _messageController,
              maxLines: 4,
              style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black : Colors.white),
              decoration: InputDecoration(
                hintText: "Briefly explain the issue...",
                hintStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black38 : Colors.white24),
                filled: true,
                fillColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox : Colors.white.withOpacity(0.05),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide(
                      color: Theme.of(context).brightness == Brightness.light ? Colors.black.withOpacity(0.05) : Colors.transparent
                  ),),

                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide(
                    color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue,
                    width: 2,
                  ),),

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                ),

                contentPadding: const EdgeInsets.all(20),
              ),
            ),
            SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: Size(double.infinity, 60),
                backgroundColor: Theme.of(context).primaryColor,
              ),
              onPressed: () async {
                DocumentSnapshot userSnap = await FirebaseFirestore.instance.collection('users').doc(user).get();
                String phone = userSnap.exists ? (userSnap.data() as Map<String, dynamic>)['phone'] ?? 'N/A' : 'N/A';

                await FirebaseFirestore.instance.collection('jobs').add({
                  'customer': user,
                  'customer_phone': phone,
                  'provider': providerName,
                  'service': serviceType,
                  'desc': _messageController.text,
                  'status': 'waiting',
                  'created_at': FieldValue.serverTimestamp(),
                });

                Navigator.pop(ctx);
                Navigator.push(ctx, MaterialPageRoute(
                  builder: (c) => WorkingWindow(pName: providerName, user: user, service: serviceType),
                ));
              },
              child: Text("SEND SERVICE REQUEST", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ?Colors.white:Colors.black, fontWeight: FontWeight.bold)),
            ),
            SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}


//Service Progress
class WorkingWindow extends StatelessWidget {
  final String pName;
  final String user;
  final String service;

  WorkingWindow({
    required this.pName,
    required this.user,
    required this.service,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("SERVICE PROGRESS")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('jobs')
            .where('customer', isEqualTo: user)
            .where('provider', isEqualTo: pName)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(child: Text("Job finalized or cancelled."));
          }

          var job = snapshot.data!.docs.first;
          var jobData = job.data() as Map<String, dynamic>;
          bool isDeclined = jobData['status'] == 'declined';
          bool isStarted = job['status'] == 'progress';
          if (isDeclined) {
            Future.delayed(Duration(seconds: 3), () {
              if (context.mounted) Navigator.pop(context); // redirectioning to the home page
            });
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cancel_outlined, color: AppColors.errorRed, size: 80),
                  SizedBox(height: 20),
                  Text(
                      "REQUEST DECLINED",
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).brightness == Brightness.light ? Colors.black : Colors.white),
                  ),
                  SizedBox(height: 10),
                  Text(
                      "The provider is currently unavailable.\nReturning to home...",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white54),
                  ),
                ],
              ),
            );
          }

          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isStarted
                            ? (Theme.of(context).brightness == Brightness.light ? Colors.green[700]! : Colors.greenAccent)
                            : (Theme.of(context).brightness == Brightness.light ? Colors.amber[800]! : Colors.amberAccent),
                        width: 4,
                      ),
                    ),
                    child: Icon(
                      isStarted ? Icons.play_lesson_outlined : Icons.timer_outlined,
                      size: 80,
                      color: isStarted
                          ? (Theme.of(context).brightness == Brightness.light ? Colors.green[700]! : Colors.greenAccent)
                          : (Theme.of(context).brightness == Brightness.light ? Colors.amber[800]! : Colors.amberAccent),
                    ),
                  ),
                  SizedBox(height: 50),
                  Text(
                    isStarted ? "EXPERT IS WORKING" : "WAITING FOR RESPONSE",
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Theme.of(context).textTheme.bodyLarge?.color,),
                  ),
                  SizedBox(height: 15),
                  Text(
                    isStarted
                        ? "$pName has arrived and is currently fixing your $service."
                        : "$pName has been notified. They will update the status once they start.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white38,),
                  ),
                  SizedBox(height: 60),
                  if (isStarted)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).brightness == Brightness.light ? const Color(0xFF10B981) : Colors.green,
                        foregroundColor: Colors.white,
                        minimumSize: Size(double.infinity, 60),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        elevation: Theme.of(context).brightness == Brightness.light ? 5 : 0,
                      ),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (c) => ReviewTab(pName: pName, service: service, customer: user),
                        ),
                      ),
                      child: Text("COMPLETE & PAY", style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  SizedBox(height: 20),
                  TextButton(
                    onPressed: () async {
                      await job.reference.delete();
                      Navigator.pop(context);
                    },
                    child: Text("Cancel Order", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.red[700] : Colors.redAccent,fontWeight: FontWeight.w600),),
                  )
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}


// review window
class ReviewTab extends StatefulWidget {
  final String pName;
  final String service;
  final String customer;

  ReviewTab({
    required this.pName,
    required this.service,
    required this.customer,
  });

  @override
  _ReviewTabState createState() => _ReviewTabState();
}

class _ReviewTabState extends State<ReviewTab> {
  double selectedRating = 3.0;
  bool isSubmitting = false;

  //Done job and append trust score
  void _processPaymentAndFeedback() async {
    setState(() => isSubmitting = true);
    DocumentSnapshot providerDoc = await FirebaseFirestore.instance
        .collection('providers')
        .doc(widget.pName)
        .get();
    double currentScore = (providerDoc['trust_score'] ?? 5.0).toDouble();
    double rawNewScore = currentScore + ((selectedRating - 3.0) * 0.1);
    if (rawNewScore > 10.0) rawNewScore = 10.0;
    if (rawNewScore < 0.0) rawNewScore = 0.0;
    double finalScore = double.parse(rawNewScore.toStringAsFixed(1));

    try {
      // Update provider table
      await FirebaseFirestore.instance.collection('providers').doc(widget.pName).update({
        'trust_score': finalScore,
        'services_done': FieldValue.increment(1),
      });

      // Update active_provider table so that the trust score is instantly updated
      await FirebaseFirestore.instance.collection('active_providers').doc(widget.pName).update({
        'trust_score': finalScore,
        'services_done': FieldValue.increment(1),
      });

      // Clear the job entry
      var jobs = await FirebaseFirestore.instance
          .collection('jobs')
          .where('provider', isEqualTo: widget.pName)
          .where('customer', isEqualTo: widget.customer)
          .get();

      for (var doc in jobs.docs) {
        await doc.reference.delete();
      }

      // reset session
      var userDoc = await FirebaseFirestore.instance.collection('users').doc(widget.customer).get();

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (c) => HomePage(
            username: widget.customer,
            userLocation: userDoc['address'],
          ),
        ),
            (r) => false,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              backgroundColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox: AppColors.surface,
              content: Text("Error: $e", style: TextStyle(color: AppColors.errorRed)),),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("RATE THE EXPERIENCE")),
      body: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          children: [
            SizedBox(height: 20),
            Text(
              "Job Completed!",
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Theme.of(context).brightness == Brightness.light ? const Color(0xFF11D628) : Colors.greenAccent,),
            ),
            SizedBox(height: 10),
            Text("How would you rate ${widget.pName}'s work?", textAlign: TextAlign.center, style: TextStyle(
                color: Theme.of(context).brightness == Brightness.light ? const Color(0xFF1E293B) : Colors.white70),),
            SizedBox(height: 50),
            RatingBar.builder(
              initialRating: 3,
              minRating: 1,
              itemCount: 5,
              itemBuilder: (context, _) => Icon(Icons.star, color: Theme.of(context).brightness == Brightness.light ? const Color(0xFFFF8F00) : AppColors.accentOrange),
              onRatingUpdate: (rating) => setState(() => selectedRating = rating),
            ),
            Spacer(),
            if (isSubmitting)
              CircularProgressIndicator()
            else
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).brightness == Brightness.light ? const Color(0xFF10B981): Colors.green,
                  foregroundColor: Colors.white,
                  minimumSize: Size(double.infinity, 65),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  elevation: Theme.of(context).brightness == Brightness.light ? 4 : 0,
                ),
                onPressed: _processPaymentAndFeedback,
                child: Text("FINALIZE & PAY", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ),
            SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}


//NEW ACCOUNT CREATION
class CreateAccountPage extends StatefulWidget {
  @override
  _CreateAccountPageState createState() => _CreateAccountPageState();
}

class _CreateAccountPageState extends State<CreateAccountPage> {
  bool isProvider = false;

  final TextEditingController _u = TextEditingController();
  final TextEditingController _p = TextEditingController();
  final TextEditingController _a = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _email = TextEditingController();

  String selectedService = "Electrician";

  Future<String?> _getCurrentCity() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return null;
    }
    try {
      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      List<Placemark> placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
      return placemarks[0].locality;
    } catch (e) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("JOIN FIXIFY NETWORK")),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(35),
        child: Column(
          children: [
            DropdownButtonFormField<bool>(
              value: isProvider,
              dropdownColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox : AppColors.surface,
              decoration: InputDecoration(labelText: "I am a...",labelStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white60)),
              items: [
                DropdownMenuItem(value: false, child: Text("Customer Looking for Help")),
                DropdownMenuItem(value: true, child: Text("Service Professional")),
              ],
              onChanged: (val) => setState(() => isProvider = val!),
            ),
            SizedBox(height: 25),
            TextField(controller: _u,
                decoration: InputDecoration(
                    labelText: "Choose Username",
                    labelStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white60),
                    prefixIcon: Icon(Icons.person),
                    enabledBorder: InputBorder.none,
                    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue, width: 2),),
                )),
            SizedBox(height: 15),
            TextField(controller: _p,
                decoration: InputDecoration(
                    labelText: "Choose Password",
                    labelStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white60),
                    prefixIcon: Icon(Icons.lock),
                    enabledBorder: InputBorder.none,
                    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue, width: 2),),
                ),
                obscureText: true),
            SizedBox(height: 15),
            TextField(controller: _a,
                decoration: InputDecoration(labelText: isProvider ? "Primary City" : "Full Address",
                    labelStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white60),
                    prefixIcon: Icon(Icons.map),
                    enabledBorder: InputBorder.none,
                    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue, width: 2),),
                )),
            SizedBox(height: 15),


            IntlPhoneField(
              controller: _phone,
              style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black : Colors.white),
              dropdownTextStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black : Colors.white),
              cursorColor: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue,
              decoration: InputDecoration(
                labelText: "Phone Number",
                labelStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white60),
                filled: true,
                fillColor: Theme.of(context).brightness == Brightness.light ? Colors.white:AppColors.background,
                prefixIcon: Icon(Icons.phone, color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue:AppColors.accentBlue),
                contentPadding: EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: Theme.of(context).brightness == Brightness.light ? BorderSide(color: Colors.grey[300]!) : BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue :AppColors.accentBlue, width: 1.5),
                ),
              ),
              initialCountryCode: 'IN', // Sets default to India
              dropdownIconPosition: IconPosition.trailing,
              dropdownIcon: Icon(Icons.arrow_drop_down, color: Theme.of(context).brightness == Brightness.light ? Colors.black54 :Colors.white70),
              onChanged: (phone) {
                print(phone.completeNumber);
              },
            ),


            if (!isProvider) ...[
              SizedBox(height: 15),
              TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress, // Optimizes keyboard for @ and .com
                  decoration: InputDecoration(
                      labelText: "Email Address",
                      labelStyle: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white60),
                      prefixIcon: Icon(Icons.email_outlined),
                    enabledBorder: InputBorder.none,
                    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue, width: 2),),
                  )
              ),
            ],

            if (isProvider) ...[
              SizedBox(height: 25),
              DropdownButtonFormField<String>(
                value: selectedService,
                decoration: InputDecoration(labelText: "Select Your Specialty"),
                dropdownColor: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox : AppColors.surface,
                items: ["Electrician", "Plumber", "Carpenter", "Mechanic"].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (v) => setState(() => selectedService = v!),
              ),
            ],

            SizedBox(height: 50),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: Size(double.infinity, 60),
                backgroundColor: Theme.of(context).brightness == Brightness.light?AppColors.lightaccentblue: AppColors.accentBlue,
                foregroundColor: Theme.of(context).brightness == Brightness.light ? Colors.white:Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              onPressed: () async {
                final String chosenUsername = _u.text.trim();
                String targetCollection = isProvider ? "providers" : "users";
                try{
                  DocumentSnapshot docCheck = await FirebaseFirestore.instance.collection(targetCollection).doc(chosenUsername).get();
                  if(docCheck.exists){
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                          backgroundColor: AppColors.surface,
                          title: Text("Username Unavailable", style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                      content: Text("A ${isProvider ? 'provider' : 'user'} with this name already exists. Please choose another."),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: Text("OK", style: TextStyle(color: AppColors.accentBlue)), ),
                      ],
                    ),


                );
                    return;
                  }
                } catch (e) {
                  print("Error during sign up: $e");
                  showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                          backgroundColor: AppColors.surface,
                          title: Text("Registration Failed", style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                          content: Text("Something went wrong. Please check your connection and try again.",style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color)),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx),child: Text("OK", style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue))),
                          ],
                      ),
                  );
                }

                try {
                  String firebaseEmail = isProvider
                      ? "pro_${chosenUsername.toLowerCase()}@fixify.com"
                      : _email.text.trim();

                  UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
                    email: firebaseEmail,
                    password: _p.text.trim(),
                  );

                  await userCredential.user?.updateDisplayName(chosenUsername);
                  await userCredential.user?.reload();
                } catch (authError) {
                  print("Auth Error: $authError");
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Auth Failed: ${authError.toString()}")),
                  );
                  return;
                }

                if (isProvider) {
                  await FirebaseFirestore.instance.collection('providers').doc(_u.text).set({
                    'username': _u.text,
                    'password': _p.text,
                    'city': _a.text,
                    'phone': _phone.text,
                    'service': selectedService,
                    'trust_score': 5.0,
                    'verified': false,
                    'services_done': 0,
                  });
                  //Route to verification page
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => WaitingVerificationPage(username: _u.text)));
                } else {
                  await FirebaseFirestore.instance.collection('users').doc(_u.text).set({
                    'username': _u.text,
                    'password': _p.text,
                    'address': _a.text,
                    'email': _email.text,
                    'phone': _phone.text,
                  });

                  String? liveCity = await _getCurrentCity();
                  String finalCity = liveCity ?? _a.text;

                  // After saving to 'users' collection...
                  await FirebaseFirestore.instance.collection('active_users').doc(chosenUsername).set({
                    'username': chosenUsername,
                    'location': finalCity,
                    'phone': _phone.text,
                  });
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => HomePage(username: _u.text, userLocation: _a.text)));
                }
              },
              child: Text("CREATE ACCOUNT", style: TextStyle(fontWeight: FontWeight.bold)),
            )
          ],
        ),
      ),
    );
  }
}

// ADMIN homepage


class AdminHomePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text("SECURITY & VERIFICATION"),
        backgroundColor: Theme.of(context).brightness == Brightness.light ? Colors.white : AppColors.surface,
        actions: [
          IconButton(
            icon: Icon(Icons.logout, color: Colors.redAccent),
            onPressed: () {
              // Redirect to Login Page
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => LoginPage()),);
            },
          ),
        ],

      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('providers')
            .where('verified', isEqualTo: false)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(child: Text("No pending professional verifications.",
                style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black38 : Colors.white38)));
          }

          return ListView.builder(
            padding: EdgeInsets.all(20),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              return Card(
                color: Theme.of(context).brightness == Brightness.light ? AppColors.lighttextbox:AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                  side: BorderSide(color: Theme.of(context).brightness == Brightness.light ? Colors.black.withOpacity(0.05) : Colors.transparent),
                ),
                elevation: Theme.of(context).brightness == Brightness.light ? 2 : 0,

                child: ListTile(
                  title: Text(doc['username'],style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18,color: Theme.of(context).textTheme.bodyLarge?.color)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("${doc['service']} - ${doc['city']} • ${doc['services_done'] ?? 0} Jobs Done",
                          style: TextStyle(color: Theme.of(context).brightness == Brightness.light ? Colors.black54 : Colors.white70)),
                      SizedBox(height: 5),

                      Row(
                        children: [
                          Icon(Icons.phone, size: 16, color: Colors.white70),
                          SizedBox(width: 5),
                          Text(doc['phone'], style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).brightness == Brightness.light ? Colors.black : Colors.white),),
                        ],
                      ),

                    ],
                  ),

                  // Approve provider
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).brightness == Brightness.light ? AppColors.lightaccentblue : AppColors.accentBlue,
                      foregroundColor: Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      await doc.reference.update({'verified': true});

                      // Index into the search collection
                      await FirebaseFirestore.instance
                          .collection('active_providers')
                          .doc(doc.id)
                          .set({
                        'username': doc['username'],
                        'service': doc['service'],
                        'location': doc['city'],
                        'trust_score': 5.0,
                        'services_done': doc['services_done'] ?? 0,
                      });
                    },
                    child: Text("VERIFY",style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}