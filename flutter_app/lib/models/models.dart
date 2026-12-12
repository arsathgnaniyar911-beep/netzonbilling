enum AppTab {
  dashboard,
  invoices,
  customers,
  payments,
  calculator,
  expenses,
  pnl,
  reports,
  settings,
}

const List<String> paymentMethods = [
  'Cash',
  'UPI',
  'Bank Transfer',
  'Cheque',
];

const List<String> expenseCategories = [
  'Rent',
  'Electricity',
  'Salary',
  'Transport',
  'Tools',
  'Miscellaneous',
];

const List<String> expensePaymentModes = [
  'Cash',
  'UPI',
  'Bank Transfer',
];

const List<String> materialCategories = [
  'Mosquito Mesh',
  'Aluminium Frame',
  'Accessories',
  'Blinds & Curtains',
  'Security Door',
  'Other Materials',
];

const List<String> materialUnits = [
  'sq.ft',
  'r.ft',
  'nos',
  'set',
  'mtr',
  'kg',
  'roll',
];

const List<String> productUnits = [
  'sq ft',
  'pieces',
  'metres',
  'units',
  'r.ft',
  'set',
  'kg',
  'roll',
];

const List<String> invoiceProductSuggestions = [
  'Mosquito Mesh',
  'Pleated Mosquito Mesh',
  'Aluminium Frame',
  'Security Door',
  'Window Accessories',
  'Roller Blinds',
  'Curtain Track & Fittings',
];

class BusinessSettings {
  final String ownerId;
  final String businessName;
  final String address;
  final String phone;
  final String email;
  final String invoicePrefix;
  final String currencySymbol;
  final String currencyCode;
  final int nextInvoiceSeq;
  final String logoUrl;
  final String logoWhiteUrl;
  final String signatureUrl;
  final String signatoryName;
  final String signatoryDesignation;
  final bool showBankDetailsOnInvoice;
  final String bankAccountHolder;
  final String bankName;
  final String bankBranchName;
  final String bankAccountNumber;
  final String bankIfscCode;
  final String bankUpiId;
  final bool showQrOnInvoice;
  final String qrCodeUrl;
  final String qrCodeMode; // 'uploaded' | 'generated' | ''
  final String qrUpiId;
  final String qrPayeeName;

  const BusinessSettings({
    required this.ownerId,
    required this.businessName,
    required this.address,
    required this.phone,
    required this.email,
    required this.invoicePrefix,
    required this.currencySymbol,
    required this.currencyCode,
    required this.nextInvoiceSeq,
    this.logoUrl = '',
    this.logoWhiteUrl = '',
    this.signatureUrl = '',
    this.signatoryName = '',
    this.signatoryDesignation = '',
    this.showBankDetailsOnInvoice = false,
    this.bankAccountHolder = '',
    this.bankName = '',
    this.bankBranchName = '',
    this.bankAccountNumber = '',
    this.bankIfscCode = '',
    this.bankUpiId = '',
    this.showQrOnInvoice = false,
    this.qrCodeUrl = '',
    this.qrCodeMode = '',
    this.qrUpiId = '',
    this.qrPayeeName = '',
  });

  factory BusinessSettings.defaults(String uid, [String? email]) {
    return BusinessSettings(
      ownerId: uid,
      businessName: 'Netzone',
      address: 'Tamil Nadu, India',
      phone: '',
      email: email ?? '',
      invoicePrefix: 'NZ',
      currencySymbol: '₹',
      currencyCode: 'INR',
      nextInvoiceSeq: 1,
    );
  }

  factory BusinessSettings.fromMap(Map<String, dynamic> map) {
    final rawName = (map['businessName'] ?? '').toString().trim();
    final normalizedName =
        rawName.isEmpty || rawName == 'Netzone Mesh & Interiors'
            ? 'Netzone'
            : rawName;

    return BusinessSettings(
      ownerId: (map['ownerId'] ?? '').toString(),
      businessName: normalizedName,
      address: (map['address'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      invoicePrefix: (map['invoicePrefix'] ?? 'NZ').toString(),
      currencySymbol: (map['currencySymbol'] ?? '₹').toString(),
      currencyCode: (map['currencyCode'] ?? 'INR').toString(),
      nextInvoiceSeq: ((map['nextInvoiceSeq'] as num?)?.toInt() ?? 1).clamp(1, 9999999),
      logoUrl: (map['logoUrl'] ?? '').toString(),
      logoWhiteUrl: (map['logoWhiteUrl'] ?? '').toString(),
      signatureUrl: (map['signatureUrl'] ?? '').toString(),
      signatoryName: (map['signatoryName'] ?? '').toString(),
      signatoryDesignation: (map['signatoryDesignation'] ?? '').toString(),
      showBankDetailsOnInvoice: map['showBankDetailsOnInvoice'] == true,
      bankAccountHolder: (map['bankAccountHolder'] ?? '').toString(),
      bankName: (map['bankName'] ?? '').toString(),
      bankBranchName: (map['bankBranchName'] ?? '').toString(),
      bankAccountNumber: (map['bankAccountNumber'] ?? '').toString(),
      bankIfscCode: (map['bankIfscCode'] ?? '').toString(),
      bankUpiId: (map['bankUpiId'] ?? '').toString(),
      showQrOnInvoice: map['showQrOnInvoice'] == true,
      qrCodeUrl: (map['qrCodeUrl'] ?? '').toString(),
      qrCodeMode: (map['qrCodeMode'] ?? '').toString(),
      qrUpiId: (map['qrUpiId'] ?? '').toString(),
      qrPayeeName: (map['qrPayeeName'] ?? '').toString(),
    );
  }
}

class Customer {
  final String id;
  final String ownerId;
  final String name;
  final String phone;
  final String address;
  final String pincode;
  final String notes;

  const Customer({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.phone,
    required this.address,
    required this.pincode,
    required this.notes,
  });

  factory Customer.fromMap(String id, Map<String, dynamic> map) {
    return Customer(
      id: id,
      ownerId: (map['ownerId'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      address: (map['address'] ?? '').toString(),
      pincode: (map['pincode'] ?? '').toString(),
      notes: (map['notes'] ?? '').toString(),
    );
  }
}

class InvoiceItem {
  final String? id;
  final int order;
  final String description;
  final double sqFeet;
  final String unit;
  final double unitPrice;
  final double lineTotal;

  const InvoiceItem({
    this.id,
    this.order = 0,
    required this.description,
    required this.sqFeet,
    this.unit = 'sq ft',
    required this.unitPrice,
    required this.lineTotal,
  });

  factory InvoiceItem.fromMap(Map<String, dynamic> map, {String? id, int fallbackOrder = 0}) {
    final sqFeetVal = ((map['sqFeet'] ?? map['quantity']) as num?)?.toDouble() ?? 0.0;
    return InvoiceItem(
      id: id,
      order: (map['order'] as num?)?.toInt() ?? fallbackOrder,
      description: (map['description'] ?? '').toString(),
      sqFeet: sqFeetVal,
      unit: (map['unit'] ?? 'sq ft').toString(),
      unitPrice: (map['unitPrice'] as num?)?.toDouble() ?? 0.0,
      lineTotal: (map['lineTotal'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class Invoice {
  final String id;
  final String ownerId;
  final String invoiceNumber;
  final String date; // YYYY-MM-DD
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final String customerPincode;
  final String workSiteAddress;
  final int itemCount;
  final List<InvoiceItem> items;
  final double subtotal;
  final double discount;
  final double labourCharges;
  final double transportCharges;
  final double total;
  final double advancePaid;
  final double paidAmount;
  final double balanceDue;
  final String paymentStatus; // 'unpaid' | 'partial' | 'paid'
  final String status; // 'active' | 'voided'
  final String voidReason;
  final String notes;

  const Invoice({
    required this.id,
    required this.ownerId,
    required this.invoiceNumber,
    required this.date,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.customerAddress,
    required this.customerPincode,
    this.workSiteAddress = '',
    this.itemCount = 0,
    this.items = const [],
    required this.subtotal,
    required this.discount,
    this.labourCharges = 0,
    this.transportCharges = 0,
    required this.total,
    required this.advancePaid,
    required this.paidAmount,
    required this.balanceDue,
    required this.paymentStatus,
    this.status = 'active',
    this.voidReason = '',
    required this.notes,
  });

  factory Invoice.fromMap(String id, Map<String, dynamic> map) {
    final rawItems = map['items'];
    final parsedItems = <InvoiceItem>[];
    if (rawItems is List) {
      for (var i = 0; i < rawItems.length; i++) {
        final item = rawItems[i];
        if (item is Map) {
          parsedItems.add(
            InvoiceItem.fromMap(
              Map<String, dynamic>.from(item),
              fallbackOrder: i,
            ),
          );
        }
      }
    }

    return Invoice(
      id: id,
      ownerId: (map['ownerId'] ?? '').toString(),
      invoiceNumber: (map['invoiceNumber'] ?? '').toString(),
      date: (map['date'] ?? '').toString(),
      customerId: (map['customerId'] ?? '').toString(),
      customerName: (map['customerName'] ?? '').toString(),
      customerPhone: (map['customerPhone'] ?? '').toString(),
      customerAddress: (map['customerAddress'] ?? '').toString(),
      customerPincode: (map['customerPincode'] ?? '').toString(),
      workSiteAddress: (map['workSiteAddress'] ?? '').toString(),
      itemCount: (map['itemCount'] as num?)?.toInt() ?? parsedItems.length,
      items: parsedItems,
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0.0,
      discount: (map['discount'] as num?)?.toDouble() ?? 0.0,
      labourCharges: (map['labourCharges'] as num?)?.toDouble() ?? 0.0,
      transportCharges: (map['transportCharges'] as num?)?.toDouble() ?? 0.0,
      total: (map['total'] as num?)?.toDouble() ?? 0.0,
      advancePaid: (map['advancePaid'] as num?)?.toDouble() ?? 0.0,
      paidAmount: (map['paidAmount'] as num?)?.toDouble() ?? 0.0,
      balanceDue: (map['balanceDue'] as num?)?.toDouble() ?? 0.0,
      paymentStatus: (map['paymentStatus'] ?? 'unpaid').toString(),
      status: (map['status'] ?? 'active').toString(),
      voidReason: (map['voidReason'] ?? '').toString(),
      notes: (map['notes'] ?? '').toString(),
    );
  }
}

class MaterialLine {
  final String category;
  final String name;
  final double quantity;
  final String unit;
  final double unitCost;
  final double totalCost;

  const MaterialLine({
    required this.category,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.unitCost,
    required this.totalCost,
  });

  MaterialLine copyWith({
    String? category,
    String? name,
    double? quantity,
    String? unit,
    double? unitCost,
    double? totalCost,
  }) {
    return MaterialLine(
      category: category ?? this.category,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      unitCost: unitCost ?? this.unitCost,
      totalCost: totalCost ?? this.totalCost,
    );
  }

  Map<String, dynamic> toMap() => {
        'category': category,
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'unitCost': unitCost,
        'totalCost': totalCost,
      };

  factory MaterialLine.fromMap(Map<String, dynamic> map) {
    return MaterialLine(
      category: (map['category'] ?? 'Mosquito Mesh').toString(),
      name: (map['name'] ?? '').toString(),
      quantity: (map['quantity'] as num?)?.toDouble() ?? 0.0,
      unit: (map['unit'] ?? 'sq.ft').toString(),
      unitCost: (map['unitCost'] as num?)?.toDouble() ?? 0.0,
      totalCost: (map['totalCost'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class JobCosting {
  final String id;
  final String ownerId;
  final String jobTitle;
  final String date; // YYYY-MM-DD
  final String customerId;
  final String customerName;
  final String invoiceId;
  final String invoiceNumber;
  final double estimatedSellingPrice;
  final List<MaterialLine> materials;
  final double totalMaterialCost;
  final double labourCost;
  final double transportCost;
  final double installationCost;
  final double otherJobCost;
  final double totalJobCost;
  final double estimatedProfit;
  final String notes;

  const JobCosting({
    required this.id,
    required this.ownerId,
    required this.jobTitle,
    required this.date,
    required this.customerId,
    required this.customerName,
    required this.invoiceId,
    required this.invoiceNumber,
    required this.estimatedSellingPrice,
    required this.materials,
    required this.totalMaterialCost,
    required this.labourCost,
    required this.transportCost,
    required this.installationCost,
    required this.otherJobCost,
    required this.totalJobCost,
    required this.estimatedProfit,
    required this.notes,
  });

  factory JobCosting.fromMap(String id, Map<String, dynamic> map) {
    final rawMaterials = map['materials'];
    final mats = <MaterialLine>[];
    if (rawMaterials is List) {
      for (final item in rawMaterials) {
        if (item is Map) {
          mats.add(MaterialLine.fromMap(Map<String, dynamic>.from(item)));
        }
      }
    }
    return JobCosting(
      id: id,
      ownerId: (map['ownerId'] ?? '').toString(),
      jobTitle: (map['jobTitle'] ?? '').toString(),
      date: (map['date'] ?? '').toString(),
      customerId: (map['customerId'] ?? '').toString(),
      customerName: (map['customerName'] ?? '').toString(),
      invoiceId: (map['invoiceId'] ?? '').toString(),
      invoiceNumber: (map['invoiceNumber'] ?? '').toString(),
      estimatedSellingPrice:
          (map['estimatedSellingPrice'] as num?)?.toDouble() ?? 0.0,
      materials: mats,
      totalMaterialCost: (map['totalMaterialCost'] as num?)?.toDouble() ?? 0.0,
      labourCost: (map['labourCost'] as num?)?.toDouble() ?? 0.0,
      transportCost: (map['transportCost'] as num?)?.toDouble() ?? 0.0,
      installationCost: (map['installationCost'] as num?)?.toDouble() ?? 0.0,
      otherJobCost: (map['otherJobCost'] as num?)?.toDouble() ?? 0.0,
      totalJobCost: (map['totalJobCost'] as num?)?.toDouble() ?? 0.0,
      estimatedProfit: (map['estimatedProfit'] as num?)?.toDouble() ?? 0.0,
      notes: (map['notes'] ?? '').toString(),
    );
  }
}

class Expense {
  final String id;
  final String ownerId;
  final String date; // YYYY-MM-DD
  final String category;
  final String description;
  final double amount;
  final String paymentMode;

  const Expense({
    required this.id,
    required this.ownerId,
    required this.date,
    required this.category,
    required this.description,
    required this.amount,
    required this.paymentMode,
  });

  factory Expense.fromMap(String id, Map<String, dynamic> map) {
    return Expense(
      id: id,
      ownerId: (map['ownerId'] ?? '').toString(),
      date: (map['date'] ?? '').toString(),
      category: (map['category'] ?? 'Miscellaneous').toString(),
      description: (map['description'] ?? '').toString(),
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      paymentMode: (map['paymentMode'] ?? 'Cash').toString(),
    );
  }
}

class Payment {
  final String id;
  final String ownerId;
  final String invoiceId;
  final String invoiceNumber;
  final String customerId;
  final String customerName;
  final String date; // YYYY-MM-DD
  final double amount;
  final String method;
  final bool isAdvance;
  final String reference;

  const Payment({
    required this.id,
    required this.ownerId,
    required this.invoiceId,
    required this.invoiceNumber,
    required this.customerId,
    required this.customerName,
    required this.date,
    required this.amount,
    required this.method,
    required this.isAdvance,
    required this.reference,
  });

  factory Payment.fromMap(String id, Map<String, dynamic> map) {
    return Payment(
      id: id,
      ownerId: (map['ownerId'] ?? '').toString(),
      invoiceId: (map['invoiceId'] ?? '').toString(),
      invoiceNumber: (map['invoiceNumber'] ?? '').toString(),
      customerId: (map['customerId'] ?? '').toString(),
      customerName: (map['customerName'] ?? '').toString(),
      date: (map['date'] ?? '').toString(),
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      method: (map['method'] ?? 'Cash').toString(),
      isAdvance: map['isAdvance'] == true,
      reference: (map['reference'] ?? '').toString(),
    );
  }
}

class MonthlyPnLSummary {
  final String month; // YYYY-MM
  final double invoicedSales;
  final int invoicedCount;
  final double totalDiscounts;
  final double cashCollected;
  final double advanceCollected;
  final double balanceCollected;
  final int paymentCount;
  final double monthPendingReceivables;
  final double totalOutstandingReceivables;
  final double materialCosts;
  final double labourCosts;
  final double jobTransportCosts;
  final double installationCosts;
  final double otherJobCosts;
  final double totalDirectJobCosts;
  final double grossProfit;
  final Map<String, double> operatingExpensesByCategory;
  final double totalOperatingExpenses;
  final double totalAllCosts;
  final double netProfitAccrual;
  final double netProfitMarginPct;
  final double netCashFlow;

  const MonthlyPnLSummary({
    required this.month,
    required this.invoicedSales,
    required this.invoicedCount,
    required this.totalDiscounts,
    required this.cashCollected,
    required this.advanceCollected,
    required this.balanceCollected,
    required this.paymentCount,
    required this.monthPendingReceivables,
    required this.totalOutstandingReceivables,
    required this.materialCosts,
    required this.labourCosts,
    required this.jobTransportCosts,
    required this.installationCosts,
    required this.otherJobCosts,
    required this.totalDirectJobCosts,
    required this.grossProfit,
    required this.operatingExpensesByCategory,
    required this.totalOperatingExpenses,
    required this.totalAllCosts,
    required this.netProfitAccrual,
    required this.netProfitMarginPct,
    required this.netCashFlow,
  });
}

class FlaggedTestCandidate {
  final String collection; // 'customers' | 'invoices' | 'jobCostings' | 'expenses'
  final String id;
  final String label;
  final String reason;
  final String dependentWarning;
  final bool canDeleteSafely;

  const FlaggedTestCandidate({
    required this.collection,
    required this.id,
    required this.label,
    required this.reason,
    required this.dependentWarning,
    required this.canDeleteSafely,
  });
}
