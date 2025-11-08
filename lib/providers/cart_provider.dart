import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// ============================
////  Part 1: Cart Item Model
/// ============================
class CartItem {
  final String id;
  final String name;
  final double price;
  int quantity;

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    this.quantity = 1,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'quantity': quantity,
    };
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'],
      name: json['name'],
      price: (json['price'] as num).toDouble(),
      quantity: json['quantity'],
    );
  }
}

/// ============================
///  Part 2: Cart Provider
/// ============================
class CartProvider with ChangeNotifier {
  List<CartItem> _items = [];

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _userId;
  StreamSubscription? _authSubscription;

  // Getters
  List<CartItem> get items => _items;

  int get itemCount =>
      _items.fold(0, (sum, item) => sum + item.quantity);

  double get totalPrice =>
      _items.fold(0, (sum, item) => sum + (item.price * item.quantity));

  /// -----------------------------
  /// FIXED CONSTRUCTOR
  /// -----------------------------
  CartProvider() {
    print("CartProvider created.");
  }

  /// -----------------------------
  /// NEW: Initialize Auth Listener
  /// -----------------------------
  void initializeAuthListener() {
    print("CartProvider auth listener initialized.");

    _authSubscription = _auth.authStateChanges().listen((User? user) {
      if (user == null) {
        print("User logged out → clearing cart.");
        _userId = null;
        _items = [];
      } else {
        print("User logged in as: ${user.uid} → fetching cart...");
        _userId = user.uid;
        _fetchCart();
      }
      notifyListeners();
    });
  }

  Future<void> _fetchCart() async {
    if (_userId == null) return;

    try {
      final doc = await _firestore.collection('userCarts').doc(_userId).get();

      if (doc.exists && doc.data()!['cartItems'] != null) {
        final List<dynamic> cartData = doc.data()!['cartItems'];
        _items = cartData.map((item) => CartItem.fromJson(item)).toList();
      } else {
        _items = [];
      }
    } catch (e) {
      _items = [];
    }
    notifyListeners();
  }

  Future<void> _saveCart() async {
    if (_userId == null) return;

    final List<Map<String, dynamic>> cartData =
    _items.map((item) => item.toJson()).toList();

    await _firestore.collection('userCarts').doc(_userId).set({
      'cartItems': cartData,
    });
  }

  void addItem(String id, String name, double price) {
    var index = _items.indexWhere((item) => item.id == id);

    if (index != -1) {
      _items[index].quantity++;
    } else {
      _items.add(CartItem(id: id, name: name, price: price));
    }

    _saveCart();
    notifyListeners();
  }

  void removeItem(String id) {
    _items.removeWhere((item) => item.id == id);
    _saveCart();
    notifyListeners();
  }

  Future<void> placeOrder() async {
    if (_userId == null || _items.isEmpty) return;

    await _firestore.collection('orders').add({
      'userId': _userId,
      'items': _items.map((item) => {
        'id': item.id,
        'name': item.name,
        'price': item.price,
        'quantity': item.quantity,
      }).toList(),
      'total': totalPrice,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> clearCart() async {
    _items.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
