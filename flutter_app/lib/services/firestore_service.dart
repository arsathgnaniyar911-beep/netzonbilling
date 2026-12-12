import 'dart:convert';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase_options.dart';
import '../models/models.dart';
import '../utils/format.dart';

enum OperationType {
  create,
  update,
  delete,
  list,
  get,
  write,
}

class FirestoreService {
  FirebaseFirestore get _db => FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: DefaultFirebaseOptions.firestoreDatabaseId,
      );

  Never _handleFirestoreError(
    Object error,
    OperationType operationType,
    String path, {
    String? userId,
    String? email,
  }) {
    final errMsg = error.toString();
    final info = {
      'error': errMsg,
      'operationType': operationType.name,
      'path': path,
      'userId': userId,
      'email': email,
    };
    debugPrint('Firestore Error: ${jsonEncode(info)}');

    if (errMsg.toLowerCase().contains('permission-denied') ||
        errMsg.toLowerCase().contains('missing or insufficient permissions')) {
      throw Exception(
        'Access denied ($operationType on $path). Please sign in with the authorized owner account (netzonefabrics@gmail.com).',
      );
    }
    if (error is Exception) throw error;
    throw Exception(errMsg);
  }

  String createClientDocumentId(String collectionName) {
    return _db.collection(collectionName).doc().id;
  }

  Future<void> testFirestoreConnection() async {
    try {
      await _db
          .doc('test/connection')
          .get(const GetOptions(source: Source.server));
    } catch (e) {
      if (e.toString().toLowerCase().contains('client is offline')) {
        debugPrint('Firestore appears offline. Check Firebase configuration.');
      }
    }
  }

  // --- Business Settings ---

  Future<BusinessSettings> ensureBusinessSettings(String uid, [String? email]) async {
    final ref = _db.collection('settings').doc(uid);
    try {
      final snap = await ref.get();
      if (!snap.exists || snap.data() == null) {
        final defaults = BusinessSettings.defaults(uid, email);
        await ref.set({
          'ownerId': defaults.ownerId,
          'businessName': defaults.businessName,
          'address': defaults.address,
          'phone': defaults.phone,
          'email': defaults.email,
          'invoicePrefix': defaults.invoicePrefix,
          'currencySymbol': defaults.currencySymbol,
          'currencyCode': defaults.currencyCode,
          'nextInvoiceSeq': defaults.nextInvoiceSeq,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return defaults;
      }
      final existing = BusinessSettings.fromMap(snap.data()!);
      if (snap.data()!['businessName'] == 'Netzone Mesh & Interiors') {
        try {
          await updateBusinessSettings(
            uid,
            businessName: 'Netzone',
            address: existing.address,
            phone: existing.phone,
            email: existing.email,
            invoicePrefix: existing.invoicePrefix,
            currencySymbol: existing.currencySymbol,
            currencyCode: existing.currencyCode,
          );
        } catch (e) {
          debugPrint('Settings businessName migration skipped: $e');
        }
      }
      return existing;
    } catch (e) {
      _handleFirestoreError(e, OperationType.get, 'settings/$uid', userId: uid);
    }
  }

  Stream<BusinessSettings?> subscribeToSettings(String uid) {
    return _db.collection('settings').doc(uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return BusinessSettings.fromMap(snap.data()!);
    });
  }

  Future<void> updateBusinessSettings(
    String uid, {
    required String businessName,
    required String address,
    required String phone,
    required String email,
    required String invoicePrefix,
    required String currencySymbol,
    required String currencyCode,
  }) async {
    final cleanPrefix = invoicePrefix
        .replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '')
        .toUpperCase();
    final safePrefix = sanitizeText(cleanPrefix.isEmpty ? 'NZ' : cleanPrefix, BlueprintLimits.maxPrefix);
    final safeName = sanitizeText(businessName, BlueprintLimits.maxName);
    if (safeName.isEmpty) {
      throw Exception('Business name is required.');
    }

    try {
      await _db.collection('settings').doc(uid).update({
        'businessName': safeName,
        'address': sanitizeText(address, BlueprintLimits.maxAddress),
        'phone': sanitizeText(phone, BlueprintLimits.maxPhone),
        'email': sanitizeText(email, 120),
        'invoicePrefix': safePrefix.isEmpty ? 'NZ' : safePrefix,
        'currencySymbol': sanitizeText(currencySymbol.isEmpty ? '₹' : currencySymbol, 5),
        'currencyCode': sanitizeText(currencyCode.isEmpty ? 'INR' : currencyCode, 5),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.update, 'settings/$uid', userId: uid);
    }
  }

  Future<void> updateBusinessLogo(
    String uid,
    String logoUrl,
    String logoWhiteUrl,
  ) async {
    if (logoUrl.length > 350000 || logoWhiteUrl.length > 350000) {
      throw Exception('Logo image is too large to save.');
    }
    try {
      await _db.collection('settings').doc(uid).update({
        'logoUrl': logoUrl,
        'logoWhiteUrl': logoWhiteUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.update, 'settings/$uid', userId: uid);
    }
  }

  Future<void> updateBusinessSignature(
    String uid, {
    required String signatureUrl,
    required String signatoryName,
    required String signatoryDesignation,
  }) async {
    if (signatureUrl.length > 150000) {
      throw Exception('Signature image is too large. Please upload a smaller image.');
    }
    try {
      await _db.collection('settings').doc(uid).update({
        'signatureUrl': signatureUrl,
        'signatoryName': sanitizeText(signatoryName, 120),
        'signatoryDesignation': sanitizeText(signatoryDesignation, 120),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.update, 'settings/$uid', userId: uid);
    }
  }

  Future<void> updateSignatoryInfo(
    String uid, {
    required String signatoryName,
    required String signatoryDesignation,
  }) async {
    try {
      await _db.collection('settings').doc(uid).update({
        'signatoryName': sanitizeText(signatoryName, 120),
        'signatoryDesignation': sanitizeText(signatoryDesignation, 120),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.update, 'settings/$uid', userId: uid);
    }
  }

  Future<void> updateBankDetails(
    String uid, {
    required bool showBankDetailsOnInvoice,
    required String bankAccountHolder,
    required String bankName,
    required String bankBranchName,
    required String bankAccountNumber,
    required String bankIfscCode,
    required String bankUpiId,
  }) async {
    try {
      await _db.collection('settings').doc(uid).update({
        'showBankDetailsOnInvoice': showBankDetailsOnInvoice,
        'bankAccountHolder': sanitizeText(bankAccountHolder, 120),
        'bankName': sanitizeText(bankName, 120),
        'bankBranchName': sanitizeText(bankBranchName, 120),
        'bankAccountNumber': sanitizeText(bankAccountNumber.replaceAll(RegExp(r'\s+'), ''), 35),
        'bankIfscCode': sanitizeText(bankIfscCode.replaceAll(RegExp(r'\s+'), '').toUpperCase(), 15),
        'bankUpiId': sanitizeText(bankUpiId, 100),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.update, 'settings/$uid', userId: uid);
    }
  }

  Future<void> updatePaymentQrSettings(
    String uid, {
    required bool showQrOnInvoice,
    required String qrCodeUrl,
    required String qrCodeMode,
    required String qrUpiId,
    required String qrPayeeName,
  }) async {
    if (qrCodeUrl.length > 150000) {
      throw Exception('QR image is too large. Please upload a smaller image.');
    }
    try {
      await _db.collection('settings').doc(uid).update({
        'showQrOnInvoice': showQrOnInvoice,
        'qrCodeUrl': qrCodeUrl,
        'qrCodeMode': qrCodeMode,
        'qrUpiId': sanitizeText(qrUpiId, 100),
        'qrPayeeName': sanitizeText(qrPayeeName, 120),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.update, 'settings/$uid', userId: uid);
    }
  }

  // --- Realtime Subscriptions ---

  Stream<List<Customer>> subscribeToCustomers(String uid) {
    return _db
        .collection('customers')
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => Customer.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  Stream<List<Invoice>> subscribeToInvoices(String uid) {
    return _db
        .collection('invoices')
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => Invoice.fromMap(d.id, d.data())).toList()
        ..sort((a, b) {
          final dc = b.date.compareTo(a.date);
          return dc != 0 ? dc : b.invoiceNumber.compareTo(a.invoiceNumber);
        });
      return list;
    });
  }

  Stream<List<JobCosting>> subscribeToJobCostings(String uid) {
    return _db
        .collection('jobCostings')
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => JobCosting.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }

  Stream<List<Expense>> subscribeToExpenses(String uid) {
    return _db
        .collection('expenses')
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => Expense.fromMap(d.id, d.data())).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }

  Stream<List<Payment>> subscribeToPayments(String uid) {
    return _db
        .collection('payments')
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => Payment.fromMap(d.id, d.data())).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }

  // --- Customers CRUD ---

  Future<String> saveCustomer(
    String uid, {
    required String name,
    required String phone,
    required String address,
    required String pincode,
    required String notes,
    String? existingId,
  }) async {
    final cleanName = sanitizeText(name, BlueprintLimits.maxName);
    final cleanPhone = sanitizeText(phone, BlueprintLimits.maxPhone);
    final cleanAddress = sanitizeText(address, BlueprintLimits.maxAddress);
    final cleanPincode = sanitizeText(pincode, 10);
    final cleanNotes = sanitizeText(notes, BlueprintLimits.maxNotes);

    if (cleanName.isEmpty) {
      throw Exception('Customer name is required.');
    }
    if (!BlueprintLimits.pincodePattern.hasMatch(cleanPincode)) {
      throw Exception('Valid 6-digit pincode is required.');
    }

    try {
      if (existingId != null && existingId.isNotEmpty) {
        await _db.collection('customers').doc(existingId).update({
          'name': cleanName,
          'phone': cleanPhone,
          'address': cleanAddress,
          'pincode': cleanPincode,
          'notes': cleanNotes,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return existingId;
      } else {
        final ref = _db.collection('customers').doc();
        await ref.set({
          'ownerId': uid,
          'name': cleanName,
          'phone': cleanPhone,
          'address': cleanAddress,
          'pincode': cleanPincode,
          'notes': cleanNotes,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return ref.id;
      }
    } catch (e) {
      _handleFirestoreError(
        e,
        existingId != null ? OperationType.update : OperationType.create,
        'customers/${existingId ?? 'new'}',
        userId: uid,
      );
    }
  }

  Future<void> deleteCustomer(String id) async {
    try {
      await _db.collection('customers').doc(id).delete();
    } catch (e) {
      _handleFirestoreError(e, OperationType.delete, 'customers/$id');
    }
  }

  // --- Invoices & Line Items Subcollection ---

  Future<List<InvoiceItem>> getInvoiceItems(
    String invoiceId, {
    List<InvoiceItem>? fallbackItems,
  }) async {
    try {
      final snap = await _db
          .collection('invoices')
          .doc(invoiceId)
          .collection('items')
          .orderBy('order')
          .get();
      if (snap.docs.isEmpty && fallbackItems != null && fallbackItems.isNotEmpty) {
        return fallbackItems;
      }
      return snap.docs
          .asMap()
          .entries
          .map((e) => InvoiceItem.fromMap(e.value.data(), id: e.value.id, fallbackOrder: e.key))
          .toList();
    } catch (e) {
      if (fallbackItems != null && fallbackItems.isNotEmpty) {
        return fallbackItems;
      }
      _handleFirestoreError(e, OperationType.list, 'invoices/$invoiceId/items');
    }
  }

  String _lockDocId(String invoiceNumber) {
    final cleaned = invoiceNumber
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9_-]'), '_');
    if (cleaned.isEmpty) return 'INV';
    return cleaned.length > 100 ? cleaned.substring(0, 100) : cleaned;
  }

  Future<({String invoiceId, String invoiceNumber, String customerId})>
      createNormalInvoice({
    required String uid,
    required String invoiceId,
    required String advancePaymentId,
    required String invoiceNumber,
    required String date,
    required String customerId,
    required String customerName,
    required String customerPhone,
    required String customerAddress,
    required String customerPincode,
    required String workSiteAddress,
    required bool saveNewCustomer,
    required List<InvoiceItem> items,
    required double discount,
    required double labourCharges,
    required double transportCharges,
    required double advancePaid,
    required String advanceMethod,
    required String notes,
    bool autoAssignIfDuplicate = true,
  }) async {
    if (!BlueprintLimits.datePattern.hasMatch(date)) {
      throw Exception('Invoice date must be in YYYY-MM-DD format.');
    }
    final cleanCustomerName = sanitizeText(customerName, BlueprintLimits.maxName);
    if (cleanCustomerName.isEmpty) {
      throw Exception('Customer name is required.');
    }
    if (items.isEmpty) {
      throw Exception('At least one material item is required.');
    }

    final calc = calculateInvoiceTotals(
      items,
      discount,
      advancePaid,
      labourCharges,
      transportCharges,
    );

    final settingsRef = _db.collection('settings').doc(uid);
    final invoiceRef = _db.collection('invoices').doc(invoiceId);
    final cleanCustPhone = sanitizeText(customerPhone, BlueprintLimits.maxPhone);
    final cleanCustAddr = sanitizeText(customerAddress, BlueprintLimits.maxAddress);
    final cleanCustPin = sanitizeText(customerPincode, 10);
    final cleanWorkSite = sanitizeText(workSiteAddress, BlueprintLimits.maxAddress);
    final cleanNotes = sanitizeText(notes, BlueprintLimits.maxNotes);

    if (saveNewCustomer &&
        customerId.isEmpty &&
        !BlueprintLimits.pincodePattern.hasMatch(cleanCustPin)) {
      throw Exception('Valid 6-digit pincode is required to save a new customer.');
    }

    const int maxTxItemCount = 350;
    final txItems = calc.items.take(maxTxItemCount).toList();
    final overflowItems = calc.items.length > maxTxItemCount
        ? calc.items.sublist(maxTxItemCount)
        : <InvoiceItem>[];

    String finalInvoiceNumber = sanitizeText(invoiceNumber, BlueprintLimits.maxInvoiceNumber);
    String finalCustomerId = customerId;

    try {
      await _db.runTransaction((tx) async {
        final existingInvSnap = await tx.get(invoiceRef);
        if (existingInvSnap.exists && existingInvSnap.data() != null) {
          final existing = existingInvSnap.data()!;
          finalInvoiceNumber = (existing['invoiceNumber'] ?? finalInvoiceNumber).toString();
          finalCustomerId = (existing['customerId'] ?? finalCustomerId).toString();
          return;
        }

        final settingsSnap = await tx.get(settingsRef);
        final settingsData = settingsSnap.data() ?? <String, dynamic>{};
        final prefix = (settingsData['invoicePrefix'] ?? 'NZ').toString();
        final currentSeq = ((settingsData['nextInvoiceSeq'] as num?)?.toInt() ?? 1).clamp(1, 9999999);

        var candidateNumber = finalInvoiceNumber.isEmpty
            ? generateInvoiceNumber(prefix, currentSeq, date)
            : finalInvoiceNumber;
        var candidateLockId = _lockDocId(candidateNumber);
        var lockRef = settingsRef.collection('invoiceNumbers').doc(candidateLockId);
        var lockSnap = await tx.get(lockRef);

        var nextSeqToStore = currentSeq + 1;

        if (lockSnap.exists) {
          if (!autoAssignIfDuplicate) {
            throw Exception('Invoice number "$candidateNumber" already exists.');
          }
          var found = false;
          for (var offset = 0; offset < 50; offset++) {
            final probeSeq = currentSeq + offset;
            final probeNum = generateInvoiceNumber(prefix, probeSeq, date);
            final probeId = _lockDocId(probeNum);
            final probeRef = settingsRef.collection('invoiceNumbers').doc(probeId);
            final probeSnap = await tx.get(probeRef);
            if (!probeSnap.exists) {
              candidateNumber = probeNum;
              lockRef = probeRef;
              nextSeqToStore = probeSeq + 1;
              found = true;
              break;
            }
          }
          if (!found) {
            throw Exception('Could not auto-assign a unique invoice number. Please enter one manually.');
          }
        }

        finalInvoiceNumber = sanitizeText(candidateNumber, BlueprintLimits.maxInvoiceNumber);

        // Optionally create customer in same atomic transaction
        if (finalCustomerId.isEmpty && saveNewCustomer) {
          final newCustomerRef = _db.collection('customers').doc();
          finalCustomerId = newCustomerRef.id;
          tx.set(newCustomerRef, {
            'ownerId': uid,
            'name': cleanCustomerName,
            'phone': cleanCustPhone,
            'address': cleanCustAddr,
            'pincode': cleanCustPin,
            'notes': '',
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Write unique invoice number lock
        tx.set(lockRef, {
          'ownerId': uid,
          'invoiceId': invoiceId,
          'invoiceNumber': finalInvoiceNumber,
          'createdAt': FieldValue.serverTimestamp(),
        });

        // Write Invoice V2 document (no inline items array!)
        tx.set(invoiceRef, {
          'ownerId': uid,
          'invoiceNumber': finalInvoiceNumber,
          'date': date,
          'customerId': finalCustomerId,
          'customerName': cleanCustomerName,
          'customerPhone': cleanCustPhone,
          'customerAddress': cleanCustAddr,
          'customerPincode': cleanCustPin,
          'workSiteAddress': cleanWorkSite,
          'itemCount': calc.items.length,
          'subtotal': calc.subtotal,
          'discount': calc.discount,
          'labourCharges': calc.labourCharges,
          'transportCharges': calc.transportCharges,
          'total': calc.total,
          'advancePaid': calc.paidAmount,
          'paidAmount': calc.paidAmount,
          'balanceDue': calc.balanceDue,
          'paymentStatus': calc.paymentStatus,
          'status': 'active',
          'voidReason': '',
          'notes': cleanNotes,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Write subcollection line items
        for (final item in txItems) {
          final itemId = (item.id != null && item.id!.isNotEmpty)
              ? item.id!
              : 'item_${item.order.toString().padLeft(4, '0')}';
          final itemRef = invoiceRef.collection('items').doc(itemId);
          tx.set(itemRef, {
            'ownerId': uid,
            'invoiceId': invoiceId,
            'order': item.order,
            'description': item.description,
            'unit': item.unit,
            'quantity': item.sqFeet,
            'unitPrice': item.unitPrice,
            'lineTotal': item.lineTotal,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Write advance payment record if > 0
        if (calc.paidAmount > 0) {
          final payRef = _db.collection('payments').doc(advancePaymentId);
          tx.set(payRef, {
            'ownerId': uid,
            'invoiceId': invoiceId,
            'invoiceNumber': finalInvoiceNumber,
            'customerId': finalCustomerId,
            'customerName': cleanCustomerName,
            'date': date,
            'amount': calc.paidAmount,
            'method': paymentMethods.contains(advanceMethod) ? advanceMethod : 'Cash',
            'isAdvance': true,
            'reference': 'Advance at billing',
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        if (settingsSnap.exists) {
          tx.update(settingsRef, {
            'nextInvoiceSeq': nextSeqToStore,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });

      // Handle any overflow items (> 350) in batched writes
      if (overflowItems.isNotEmpty) {
        const chunkSize = 400;
        for (var i = 0; i < overflowItems.length; i += chunkSize) {
          final batch = _db.batch();
          final end = math.min(i + chunkSize, overflowItems.length);
          for (var j = i; j < end; j++) {
            final item = overflowItems[j];
            final itemId = (item.id != null && item.id!.isNotEmpty)
                ? item.id!
                : 'item_${item.order.toString().padLeft(4, '0')}';
            batch.set(invoiceRef.collection('items').doc(itemId), {
              'ownerId': uid,
              'invoiceId': invoiceId,
              'order': item.order,
              'description': item.description,
              'unit': item.unit,
              'quantity': item.sqFeet,
              'unitPrice': item.unitPrice,
              'lineTotal': item.lineTotal,
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
          await batch.commit();
        }
      }

      return (
        invoiceId: invoiceId,
        invoiceNumber: finalInvoiceNumber,
        customerId: finalCustomerId,
      );
    } catch (e) {
      _handleFirestoreError(e, OperationType.write, 'invoices/$invoiceId', userId: uid);
    }
  }

  Future<void> updateNormalInvoice({
    required String uid,
    required Invoice existingInvoice,
    required String invoiceNumber,
    required String date,
    required String customerId,
    required String customerName,
    required String customerPhone,
    required String customerAddress,
    required String customerPincode,
    required String workSiteAddress,
    required List<InvoiceItem> items,
    required double discount,
    required double labourCharges,
    required double transportCharges,
    required double advancePaid,
    required String notes,
  }) async {
    if (!BlueprintLimits.datePattern.hasMatch(date)) {
      throw Exception('Invoice date must be in YYYY-MM-DD format.');
    }
    final cleanNum = sanitizeText(invoiceNumber, BlueprintLimits.maxInvoiceNumber);
    if (cleanNum.isEmpty) {
      throw Exception('Invoice number is required.');
    }
    final cleanCustomerName = sanitizeText(customerName, BlueprintLimits.maxName);
    if (cleanCustomerName.isEmpty) {
      throw Exception('Customer name is required.');
    }
    if (items.isEmpty) {
      throw Exception('At least one material item is required.');
    }

    final invoiceRef = _db.collection('invoices').doc(existingInvoice.id);
    final settingsRef = _db.collection('settings').doc(uid);

    try {
      // Load current subcollection items and existing payments before transaction
      final oldItemsSnap = await invoiceRef.collection('items').get();
      final relatedPaymentsSnap = await _db
          .collection('payments')
          .where('ownerId', isEqualTo: uid)
          .where('invoiceId', isEqualTo: existingInvoice.id)
          .get();

      final nonAdvancePaid = sumMoney(
        relatedPaymentsSnap.docs
            .where((d) => d.data()['isAdvance'] != true)
            .map((d) => (d.data()['amount'] as num?)?.toDouble() ?? 0.0),
      );
      final totalPaidInput = round2(math.max(0, advancePaid) + nonAdvancePaid);
      final calc = calculateInvoiceTotals(
        items,
        discount,
        totalPaidInput,
        labourCharges,
        transportCharges,
      );

      final oldLockId = _lockDocId(existingInvoice.invoiceNumber);
      final newLockId = _lockDocId(cleanNum);

      await _db.runTransaction((tx) async {
        if (oldLockId != newLockId) {
          final newLockRef = settingsRef.collection('invoiceNumbers').doc(newLockId);
          final newLockSnap = await tx.get(newLockRef);
          if (newLockSnap.exists &&
              newLockSnap.data()?['invoiceId'] != existingInvoice.id) {
            throw Exception('Invoice number "$cleanNum" is already assigned to another invoice.');
          }
          tx.delete(settingsRef.collection('invoiceNumbers').doc(oldLockId));
          tx.set(newLockRef, {
            'ownerId': uid,
            'invoiceId': existingInvoice.id,
            'invoiceNumber': cleanNum,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }

        // Delete previous subcollection items
        for (final doc in oldItemsSnap.docs) {
          tx.delete(doc.reference);
        }

        // Write updated subcollection items
        for (final item in calc.items) {
          final itemId = 'item_${item.order.toString().padLeft(4, '0')}';
          tx.set(invoiceRef.collection('items').doc(itemId), {
            'ownerId': uid,
            'invoiceId': existingInvoice.id,
            'order': item.order,
            'description': item.description,
            'unit': item.unit,
            'quantity': item.sqFeet,
            'unitPrice': item.unitPrice,
            'lineTotal': item.lineTotal,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        // Update invoice V2 fields
        final updateMap = <String, dynamic>{
          'invoiceNumber': cleanNum,
          'date': date,
          'customerId': customerId,
          'customerName': cleanCustomerName,
          'customerPhone': sanitizeText(customerPhone, BlueprintLimits.maxPhone),
          'customerAddress': sanitizeText(customerAddress, BlueprintLimits.maxAddress),
          'customerPincode': sanitizeText(customerPincode, 10),
          'workSiteAddress': sanitizeText(workSiteAddress, BlueprintLimits.maxAddress),
          'itemCount': calc.items.length,
          'subtotal': calc.subtotal,
          'discount': calc.discount,
          'labourCharges': calc.labourCharges,
          'transportCharges': calc.transportCharges,
          'total': calc.total,
          'advancePaid': round2(math.max(0, advancePaid)),
          'paidAmount': calc.paidAmount,
          'balanceDue': calc.balanceDue,
          'paymentStatus': calc.paymentStatus,
          'status': existingInvoice.status,
          'voidReason': existingInvoice.voidReason,
          'notes': sanitizeText(notes, BlueprintLimits.maxNotes),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (existingInvoice.items.isNotEmpty) {
          updateMap['items'] = FieldValue.delete();
        }
        tx.update(invoiceRef, updateMap);

        // Sync advance payment doc if present
        final advDocs = relatedPaymentsSnap.docs
            .where((d) => d.data()['isAdvance'] == true)
            .toList();
        if (advDocs.isNotEmpty) {
          if (advancePaid > 0) {
            tx.update(advDocs.first.reference, {
              'amount': round2(advancePaid),
              'invoiceNumber': cleanNum,
              'customerName': cleanCustomerName,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          } else {
            tx.delete(advDocs.first.reference);
          }
        } else if (advancePaid > 0) {
          final payRef = _db.collection('payments').doc();
          tx.set(payRef, {
            'ownerId': uid,
            'invoiceId': existingInvoice.id,
            'invoiceNumber': cleanNum,
            'customerId': customerId,
            'customerName': cleanCustomerName,
            'date': date,
            'amount': round2(advancePaid),
            'method': 'Cash',
            'isAdvance': true,
            'reference': 'Advance at billing',
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });
    } catch (e) {
      _handleFirestoreError(
        e,
        OperationType.update,
        'invoices/${existingInvoice.id}',
        userId: uid,
      );
    }
  }

  Future<void> voidNormalInvoice(
    String uid,
    String invoiceId,
    String reason,
  ) async {
    final cleanReason = sanitizeText(reason, 200);
    if (cleanReason.length < 3) {
      throw Exception('Please provide a clear void reason (minimum 3 characters).');
    }
    try {
      await _db.collection('invoices').doc(invoiceId).update({
        'status': 'voided',
        'voidReason': cleanReason,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.update, 'invoices/$invoiceId', userId: uid);
    }
  }

  Future<void> deleteInvoiceAndPayments(String uid, Invoice invoice) async {
    final invoiceRef = _db.collection('invoices').doc(invoice.id);
    try {
      final itemsSnap = await invoiceRef.collection('items').get();
      final paymentsSnap = await _db
          .collection('payments')
          .where('ownerId', isEqualTo: uid)
          .where('invoiceId', isEqualTo: invoice.id)
          .get();

      final lockId = _lockDocId(invoice.invoiceNumber);
      final lockRef = _db
          .collection('settings')
          .doc(uid)
          .collection('invoiceNumbers')
          .doc(lockId);

      final allDeletes = <DocumentReference>[
        ...itemsSnap.docs.map((d) => d.reference),
        ...paymentsSnap.docs.map((d) => d.reference),
        lockRef,
        invoiceRef,
      ];

      const chunkSize = 400;
      for (var i = 0; i < allDeletes.length; i += chunkSize) {
        final batch = _db.batch();
        final end = math.min(i + chunkSize, allDeletes.length);
        for (var j = i; j < end; j++) {
          batch.delete(allDeletes[j]);
        }
        await batch.commit();
      }
    } catch (e) {
      _handleFirestoreError(e, OperationType.delete, 'invoices/${invoice.id}', userId: uid);
    }
  }

  // --- Payments CRUD ---

  Future<void> recordInvoicePayment({
    required String uid,
    required String paymentId,
    required Invoice invoice,
    required double amount,
    required String date,
    required String method,
    required String reference,
  }) async {
    if (!isInvoiceActive(invoice)) {
      throw Exception('Cannot record a payment on a voided invoice.');
    }
    if (!BlueprintLimits.datePattern.hasMatch(date)) {
      throw Exception('Payment date must be in YYYY-MM-DD format.');
    }
    final cleanAmount = round2(amount);
    if (cleanAmount <= 0) {
      throw Exception('Payment amount must be greater than zero.');
    }

    final paymentRef = _db.collection('payments').doc(paymentId);
    final invoiceRef = _db.collection('invoices').doc(invoice.id);

    try {
      await _db.runTransaction((tx) async {
        final existingPay = await tx.get(paymentRef);
        if (existingPay.exists) return; // idempotent

        final invSnap = await tx.get(invoiceRef);
        if (!invSnap.exists || invSnap.data() == null) {
          throw Exception('Invoice not found.');
        }
        final invData = invSnap.data()!;
        final liveTotal = (invData['total'] as num?)?.toDouble() ?? 0.0;
        final livePaid = (invData['paidAmount'] as num?)?.toDouble() ?? 0.0;
        final liveBalance = round2(math.max(0, liveTotal - livePaid));

        if (cleanAmount > liveBalance + 0.01) {
          throw Exception(
            'Payment amount (${formatCurrency(cleanAmount)}) exceeds remaining balance (${formatCurrency(liveBalance)}).',
          );
        }

        final newPaidMinor = math.min(
          toMinorUnits(liveTotal),
          toMinorUnits(livePaid) + toMinorUnits(cleanAmount),
        );
        final newBalanceMinor = math.max(0, toMinorUnits(liveTotal) - newPaidMinor);
        final newStatus = newBalanceMinor == 0
            ? 'paid'
            : (newPaidMinor > 0 ? 'partial' : 'unpaid');

        tx.set(paymentRef, {
          'ownerId': uid,
          'invoiceId': invoice.id,
          'invoiceNumber': (invData['invoiceNumber'] ?? invoice.invoiceNumber).toString(),
          'customerId': (invData['customerId'] ?? invoice.customerId).toString(),
          'customerName': (invData['customerName'] ?? invoice.customerName).toString(),
          'date': date,
          'amount': cleanAmount,
          'method': paymentMethods.contains(method) ? method : 'Cash',
          'isAdvance': false,
          'reference': sanitizeText(reference, BlueprintLimits.maxReference),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.update(invoiceRef, {
          'paidAmount': fromMinorUnits(newPaidMinor),
          'balanceDue': fromMinorUnits(newBalanceMinor),
          'paymentStatus': newStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.write, 'payments/$paymentId', userId: uid);
    }
  }

  Future<void> deletePaymentAndRecalculate(String uid, Payment payment) async {
    final paymentRef = _db.collection('payments').doc(payment.id);
    final invoiceRef = _db.collection('invoices').doc(payment.invoiceId);

    try {
      await _db.runTransaction((tx) async {
        final invSnap = await tx.get(invoiceRef);
        tx.delete(paymentRef);

        if (invSnap.exists && invSnap.data() != null) {
          final invData = invSnap.data()!;
          final liveTotalMinor = toMinorUnits((invData['total'] as num?)?.toDouble() ?? 0.0);
          final livePaidMinor = toMinorUnits((invData['paidAmount'] as num?)?.toDouble() ?? 0.0);
          final nextPaidMinor = math.max(0, livePaidMinor - toMinorUnits(payment.amount));
          final nextBalanceMinor = math.max(0, liveTotalMinor - nextPaidMinor);
          final nextStatus = nextBalanceMinor == 0 && liveTotalMinor > 0
              ? 'paid'
              : (nextPaidMinor > 0 ? 'partial' : 'unpaid');

          tx.update(invoiceRef, {
            'paidAmount': fromMinorUnits(nextPaidMinor),
            'balanceDue': fromMinorUnits(nextBalanceMinor),
            'paymentStatus': nextStatus,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });
    } catch (e) {
      _handleFirestoreError(e, OperationType.delete, 'payments/${payment.id}', userId: uid);
    }
  }

  // --- Job Costings CRUD ---

  Future<String> saveJobCosting(
    String uid, {
    required String jobTitle,
    required String date,
    required String customerId,
    required String customerName,
    required String invoiceId,
    required String invoiceNumber,
    required double estimatedSellingPrice,
    required List<MaterialLine> materials,
    required double labourCost,
    required double transportCost,
    required double installationCost,
    required double otherJobCost,
    required String notes,
    String? existingId,
  }) async {
    final cleanTitle = sanitizeText(jobTitle, BlueprintLimits.maxTitle);
    if (cleanTitle.isEmpty) {
      throw Exception('Job title is required.');
    }
    if (!BlueprintLimits.datePattern.hasMatch(date)) {
      throw Exception('Date must be in YYYY-MM-DD format.');
    }
    if (materials.isEmpty) {
      throw Exception('Add at least one material line.');
    }

    final calc = calculateJobCostingTotals(
      materials,
      labourCost,
      transportCost,
      installationCost,
      otherJobCost,
      estimatedSellingPrice,
    );

    final payload = {
      'jobTitle': cleanTitle,
      'date': date,
      'customerId': customerId,
      'customerName': sanitizeText(customerName, BlueprintLimits.maxName),
      'invoiceId': invoiceId,
      'invoiceNumber': sanitizeText(invoiceNumber, BlueprintLimits.maxInvoiceNumber),
      'estimatedSellingPrice': calc.estimatedSellingPrice,
      'materials': calc.materials.map((m) => m.toMap()).toList(),
      'totalMaterialCost': calc.totalMaterialCost,
      'labourCost': calc.labourCost,
      'transportCost': calc.transportCost,
      'installationCost': calc.installationCost,
      'otherJobCost': calc.otherJobCost,
      'totalJobCost': calc.totalJobCost,
      'estimatedProfit': calc.estimatedProfit,
      'notes': sanitizeText(notes, BlueprintLimits.maxNotes),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      if (existingId != null && existingId.isNotEmpty) {
        await _db.collection('jobCostings').doc(existingId).update(payload);
        return existingId;
      } else {
        final ref = _db.collection('jobCostings').doc();
        await ref.set({
          'ownerId': uid,
          ...payload,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return ref.id;
      }
    } catch (e) {
      _handleFirestoreError(
        e,
        existingId != null ? OperationType.update : OperationType.create,
        'jobCostings/${existingId ?? 'new'}',
        userId: uid,
      );
    }
  }

  Future<void> deleteJobCosting(String id) async {
    try {
      await _db.collection('jobCostings').doc(id).delete();
    } catch (e) {
      _handleFirestoreError(e, OperationType.delete, 'jobCostings/$id');
    }
  }

  // --- Operating Expenses CRUD ---

  Future<String> saveExpense(
    String uid, {
    required String date,
    required String category,
    required String description,
    required double amount,
    required String paymentMode,
    String? existingId,
  }) async {
    if (!BlueprintLimits.datePattern.hasMatch(date)) {
      throw Exception('Expense date must be in YYYY-MM-DD format.');
    }
    final cleanDesc = sanitizeText(description, BlueprintLimits.maxDescription);
    if (cleanDesc.isEmpty) {
      throw Exception('Expense description is required.');
    }
    final cleanAmt = round2(amount);
    if (cleanAmt <= 0) {
      throw Exception('Expense amount must be greater than zero.');
    }

    final payload = {
      'date': date,
      'category': expenseCategories.contains(category) ? category : 'Miscellaneous',
      'description': cleanDesc,
      'amount': cleanAmt,
      'paymentMode':
          expensePaymentModes.contains(paymentMode) ? paymentMode : 'Cash',
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      if (existingId != null && existingId.isNotEmpty) {
        await _db.collection('expenses').doc(existingId).update(payload);
        return existingId;
      } else {
        final ref = _db.collection('expenses').doc();
        await ref.set({
          'ownerId': uid,
          ...payload,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return ref.id;
      }
    } catch (e) {
      _handleFirestoreError(
        e,
        existingId != null ? OperationType.update : OperationType.create,
        'expenses/${existingId ?? 'new'}',
        userId: uid,
      );
    }
  }

  Future<void> deleteExpense(String id) async {
    try {
      await _db.collection('expenses').doc(id).delete();
    } catch (e) {
      _handleFirestoreError(e, OperationType.delete, 'expenses/$id');
    }
  }

  // --- Full JSON Workspace Backup & Safe Test-Data Scanner ---

  Future<String> exportWorkspaceBackupJson(String uid) async {
    try {
      final results = await Future.wait([
        _db.collection('settings').doc(uid).get(),
        _db.collection('customers').where('ownerId', isEqualTo: uid).get(),
        _db.collection('invoices').where('ownerId', isEqualTo: uid).get(),
        _db.collection('payments').where('ownerId', isEqualTo: uid).get(),
        _db.collection('jobCostings').where('ownerId', isEqualTo: uid).get(),
        _db.collection('expenses').where('ownerId', isEqualTo: uid).get(),
      ]);

      final settingsSnap = results[0] as DocumentSnapshot<Map<String, dynamic>>;
      final customersSnap = results[1] as QuerySnapshot<Map<String, dynamic>>;
      final invoicesSnap = results[2] as QuerySnapshot<Map<String, dynamic>>;
      final paymentsSnap = results[3] as QuerySnapshot<Map<String, dynamic>>;
      final jobsSnap = results[4] as QuerySnapshot<Map<String, dynamic>>;
      final expensesSnap = results[5] as QuerySnapshot<Map<String, dynamic>>;

      final invoiceExport = <Map<String, dynamic>>[];
      for (final invDoc in invoicesSnap.docs) {
        final itemsSnap = await invDoc.reference
            .collection('items')
            .orderBy('order')
            .get();
        invoiceExport.add({
          'id': invDoc.id,
          ..._normalizeForJson(invDoc.data()),
          'subcollectionItems': itemsSnap.docs
              .map((it) => {'id': it.id, ..._normalizeForJson(it.data())})
              .toList(),
        });
      }

      final backup = {
        'exportedAt': DateTime.now().toIso8601String(),
        'projectId': DefaultFirebaseOptions.projectId,
        'databaseId': DefaultFirebaseOptions.firestoreDatabaseId,
        'ownerId': uid,
        'settings': settingsSnap.data() != null
            ? _normalizeForJson(settingsSnap.data()!)
            : null,
        'customers': customersSnap.docs
            .map((d) => {'id': d.id, ..._normalizeForJson(d.data())})
            .toList(),
        'invoices': invoiceExport,
        'payments': paymentsSnap.docs
            .map((d) => {'id': d.id, ..._normalizeForJson(d.data())})
            .toList(),
        'jobCostings': jobsSnap.docs
            .map((d) => {'id': d.id, ..._normalizeForJson(d.data())})
            .toList(),
        'expenses': expensesSnap.docs
            .map((d) => {'id': d.id, ..._normalizeForJson(d.data())})
            .toList(),
      };

      return const JsonEncoder.withIndent('  ').convert(backup);
    } catch (e) {
      _handleFirestoreError(e, OperationType.list, 'backup/$uid', userId: uid);
    }
  }

  dynamic _normalizeForJson(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), _normalizeForJson(v)));
    }
    if (value is List) {
      return value.map(_normalizeForJson).toList();
    }
    return value;
  }

  static final RegExp _testKeywordRegex = RegExp(
    r'\b(test|testing|dummy|sample|demo|fake|temp|placeholder|asdf|qwerty|12345|xyz)\b',
    caseSensitive: false,
  );

  static List<FlaggedTestCandidate> findFlaggedTestCandidates({
    required List<Customer> customers,
    required List<Invoice> invoices,
    required List<JobCosting> jobCostings,
    required List<Expense> expenses,
    required List<Payment> payments,
  }) {
    final candidates = <FlaggedTestCandidate>[];

    for (final c in customers) {
      final hasKeyword =
          _testKeywordRegex.hasMatch('${c.name} ${c.address} ${c.notes}');
      final fakePhone = RegExp(r'^(0{6,}|1{6,}|9999999999|1234567890)$')
          .hasMatch(c.phone.replaceAll(RegExp(r'\D'), ''));
      if (hasKeyword || fakePhone) {
        final linkedInvoices =
            invoices.where((i) => i.customerId == c.id).length;
        candidates.add(
          FlaggedTestCandidate(
            collection: 'customers',
            id: c.id,
            label: '${c.name} (${c.phone})',
            reason: fakePhone
                ? 'Placeholder phone pattern'
                : 'Matches test/sample naming keyword',
            dependentWarning: linkedInvoices > 0
                ? 'Linked to $linkedInvoices invoice(s). Delete or review invoices first.'
                : '',
            canDeleteSafely: linkedInvoices == 0,
          ),
        );
      }
    }

    for (final inv in invoices) {
      final itemText = inv.items.map((it) => it.description).join(' ');
      final hasKeyword = _testKeywordRegex.hasMatch(
        '${inv.invoiceNumber} ${inv.customerName} ${inv.notes} $itemText',
      );
      if (hasKeyword) {
        final linkedPayments =
            payments.where((p) => p.invoiceId == inv.id).length;
        candidates.add(
          FlaggedTestCandidate(
            collection: 'invoices',
            id: inv.id,
            label:
                '${inv.invoiceNumber} • ${inv.customerName} (${formatCurrencyCompact(inv.total)})',
            reason: 'Matches test/sample keyword in invoice metadata or notes',
            dependentWarning: linkedPayments > 0
                ? 'Also removes $linkedPayments linked payment receipt(s).'
                : '',
            canDeleteSafely: true,
          ),
        );
      }
    }

    for (final j in jobCostings) {
      final matsText = j.materials.map((m) => m.name).join(' ');
      if (_testKeywordRegex
          .hasMatch('${j.jobTitle} ${j.customerName} ${j.notes} $matsText')) {
        candidates.add(
          FlaggedTestCandidate(
            collection: 'jobCostings',
            id: j.id,
            label: '${j.jobTitle} (${formatCurrencyCompact(j.totalJobCost)})',
            reason: 'Matches test/sample keyword in job costing',
            dependentWarning: '',
            canDeleteSafely: true,
          ),
        );
      }
    }

    for (final e in expenses) {
      if (_testKeywordRegex.hasMatch(e.description)) {
        candidates.add(
          FlaggedTestCandidate(
            collection: 'expenses',
            id: e.id,
            label: '${e.category}: ${e.description} (${formatCurrencyCompact(e.amount)})',
            reason: 'Matches test/sample keyword in expense description',
            dependentWarning: '',
            canDeleteSafely: true,
          ),
        );
      }
    }

    return candidates;
  }
}
