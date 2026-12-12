import 'package:flutter_test/flutter_test.dart';
import 'package:netzone_business_manager/models/models.dart';
import 'package:netzone_business_manager/utils/format.dart';
import 'package:netzone_business_manager/utils/image_utils.dart';

void main() {
  group('Invoice Totals Calculation', () {
    test('calculates decimal sq.ft, discount, labour, transport, and balance', () {
      final items = [
        const InvoiceItem(
          description: 'Pleated Mosquito Mesh',
          sqFeet: 42.5,
          unit: 'sq ft',
          unitPrice: 120.0,
          lineTotal: 5100.0,
        ),
        const InvoiceItem(
          description: 'Aluminium Frame',
          sqFeet: 10.0,
          unit: 'r.ft',
          unitPrice: 95.5,
          lineTotal: 955.0,
        ),
      ];

      final res = calculateInvoiceTotals(items, 155.0, 2000.0, 500.0, 300.0);

      expect(res.subtotal, 6055.0);
      expect(res.discount, 155.0);
      expect(res.labourCharges, 500.0);
      expect(res.transportCharges, 300.0);
      expect(res.total, 6700.0);
      expect(res.paidAmount, 2000.0);
      expect(res.balanceDue, 4700.0);
      expect(res.paymentStatus, 'partial');
    });

    test('clamps discount to subtotal and marks paid when balance reaches zero', () {
      final items = [
        const InvoiceItem(
          description: 'Security Door',
          sqFeet: 1,
          unit: 'set',
          unitPrice: 5000.0,
          lineTotal: 5000.0,
        ),
      ];

      final res = calculateInvoiceTotals(items, 9999.0, 0.0, 0.0, 0.0);
      expect(res.subtotal, 5000.0);
      expect(res.discount, 5000.0);
      expect(res.total, 0.0);
      expect(res.balanceDue, 0.0);
      expect(res.paymentStatus, 'paid');
    });
  });

  group('Job Costing Totals Calculation', () {
    test('sums materials, direct costs, and estimates profit accurately', () {
      const mats = [
        MaterialLine(
          category: 'Mosquito Mesh',
          name: 'SS 304 Mesh',
          quantity: 100.0,
          unit: 'sq.ft',
          unitCost: 35.0,
          totalCost: 3500.0,
        ),
        MaterialLine(
          category: 'Aluminium Frame',
          name: 'Powder Coated Section',
          quantity: 40.0,
          unit: 'r.ft',
          unitCost: 45.0,
          totalCost: 1800.0,
        ),
      ];

      final res = calculateJobCostingTotals(
        mats,
        1200.0,
        400.0,
        600.0,
        200.0,
        11500.0,
      );

      expect(res.totalMaterialCost, 5300.0);
      expect(res.totalJobCost, 7700.0);
      expect(res.estimatedProfit, 3800.0);
    });
  });

  group('Monthly P&L Calculation', () {
    test('excludes voided invoices and linked payments without double counting', () {
      final invoices = [
        const Invoice(
          id: 'inv1',
          ownerId: 'u1',
          invoiceNumber: 'NZ-INV-2026-001',
          date: '2026-12-05',
          customerId: 'c1',
          customerName: 'Ramesh',
          customerPhone: '9840011111',
          customerAddress: 'Chennai',
          customerPincode: '600001',
          subtotal: 10000,
          discount: 500,
          total: 9500,
          advancePaid: 3000,
          paidAmount: 6500,
          balanceDue: 3000,
          paymentStatus: 'partial',
          status: 'active',
          notes: '',
        ),
        const Invoice(
          id: 'inv2',
          ownerId: 'u1',
          invoiceNumber: 'NZ-INV-2026-002',
          date: '2026-12-06',
          customerId: 'c2',
          customerName: 'Void Test',
          customerPhone: '9840022222',
          customerAddress: 'Chennai',
          customerPincode: '600002',
          subtotal: 5000,
          discount: 0,
          total: 5000,
          advancePaid: 5000,
          paidAmount: 5000,
          balanceDue: 0,
          paymentStatus: 'paid',
          status: 'voided',
          voidReason: 'Duplicate',
          notes: '',
        ),
      ];

      final payments = [
        const Payment(
          id: 'p1',
          ownerId: 'u1',
          invoiceId: 'inv1',
          invoiceNumber: 'NZ-INV-2026-001',
          customerId: 'c1',
          customerName: 'Ramesh',
          date: '2026-12-05',
          amount: 3000,
          method: 'Cash',
          isAdvance: true,
          reference: 'Advance at billing',
        ),
        const Payment(
          id: 'p2',
          ownerId: 'u1',
          invoiceId: 'inv1',
          invoiceNumber: 'NZ-INV-2026-001',
          customerId: 'c1',
          customerName: 'Ramesh',
          date: '2026-12-10',
          amount: 3500,
          method: 'UPI',
          isAdvance: false,
          reference: 'UTR123',
        ),
        const Payment(
          id: 'p3_voided',
          ownerId: 'u1',
          invoiceId: 'inv2',
          invoiceNumber: 'NZ-INV-2026-002',
          customerId: 'c2',
          customerName: 'Void Test',
          date: '2026-12-06',
          amount: 5000,
          method: 'Cash',
          isAdvance: true,
          reference: '',
        ),
      ];

      final jobs = [
        const JobCosting(
          id: 'j1',
          ownerId: 'u1',
          jobTitle: 'Ramesh Site',
          date: '2026-12-05',
          customerId: 'c1',
          customerName: 'Ramesh',
          invoiceId: 'inv1',
          invoiceNumber: 'NZ-INV-2026-001',
          estimatedSellingPrice: 9500,
          materials: [],
          totalMaterialCost: 4000,
          labourCost: 1000,
          transportCost: 200,
          installationCost: 300,
          otherJobCost: 0,
          totalJobCost: 5500,
          estimatedProfit: 4000,
          notes: '',
        ),
      ];

      final expenses = [
        const Expense(
          id: 'e1',
          ownerId: 'u1',
          date: '2026-12-01',
          category: 'Rent',
          description: 'Shop Rent',
          amount: 2000,
          paymentMode: 'Bank Transfer',
        ),
      ];

      final pnl = computeMonthlyPnL(
        '2026-12',
        invoices,
        payments,
        jobs,
        expenses,
      );

      expect(pnl.invoicedCount, 1);
      expect(pnl.invoicedSales, 9500.0);
      expect(pnl.cashCollected, 6500.0);
      expect(pnl.advanceCollected, 3000.0);
      expect(pnl.balanceCollected, 3500.0);
      expect(pnl.totalDirectJobCosts, 5500.0);
      expect(pnl.totalOperatingExpenses, 2000.0);
      expect(pnl.netProfitAccrual, 2000.0);
      expect(pnl.netCashFlow, -1000.0);
    });
  });

  group('Validators & Number Formatting', () {
    test('validates invoice number formatting and Indian IFSC/UPI/pincode', () {
      expect(generateInvoiceNumber('nz', 7, '2026-12-11'), 'NZ-INV-2026-007');
      expect(isValidIfscCode('hdfc0001234'), true);
      expect(isValidIfscCode('INVALID123'), false);
      expect(isValidUpiId('netzone@okicici'), true);
      expect(isValidUpiId('bad-upi'), false);
      expect(BlueprintLimits.pincodePattern.hasMatch('600001'), true);
      expect(BlueprintLimits.pincodePattern.hasMatch('60001'), false);
    });
  });
}
