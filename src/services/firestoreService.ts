import {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  onSnapshot,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
  type Unsubscribe,
} from 'firebase/firestore';
import { db, handleFirestoreError, OperationType } from '../firebase';
import {
  EXPENSE_CATEGORIES,
  EXPENSE_PAYMENT_MODES,
  MATERIAL_CATEGORIES,
  PAYMENT_METHODS,
  type BusinessSettings,
  type Customer,
  type Expense,
  type Invoice,
  type InvoiceItem,
  type JobCosting,
  type Payment,
  type PaymentMethod,
} from '../types';
import {
  BLUEPRINT_LIMITS,
  calculateInvoiceTotals,
  calculateJobCostingTotals,
  fromMinorUnits,
  generateInvoiceNumber,
  round2,
  sanitizeText,
  toMinorUnits,
} from '../utils/format';

export function createClientDocumentId(collectionName: string): string {
  return doc(collection(db, collectionName)).id;
}

export function normalizeBusinessName(name?: string | null): string {
  const trimmed = (name || '').trim();
  if (!trimmed || trimmed === 'Netzone Mesh & Interiors') {
    return 'Netzone';
  }
  return trimmed;
}

export function defaultSettingsForUser(
  uid: string,
  email?: string | null
): BusinessSettings {
  return {
    ownerId: uid,
    businessName: 'Netzone',
    address: 'Tamil Nadu, India',
    phone: '',
    email: email || '',
    invoicePrefix: 'NZ',
    currencySymbol: '₹',
    currencyCode: 'INR',
    nextInvoiceSeq: 1,
  };
}

export async function ensureBusinessSettings(
  uid: string,
  email?: string | null
): Promise<BusinessSettings> {
  const path = `settings/${uid}`;
  const ref = doc(db, 'settings', uid);
  try {
    const snap = await getDoc(ref);
    if (snap.exists()) {
      const data = snap.data() as BusinessSettings;
      if (data.businessName === 'Netzone Mesh & Interiors' || !data.businessName?.trim()) {
        await updateDoc(ref, {
          businessName: 'Netzone',
          updatedAt: serverTimestamp(),
        });
        return { ...data, businessName: 'Netzone' };
      }
      return data;
    }
    const defaults = defaultSettingsForUser(uid, email);
    await setDoc(ref, {
      ...defaults,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    return defaults;
  } catch (error) {
    handleFirestoreError(error, OperationType.WRITE, path);
  }
}

export async function updateBusinessSettings(
  uid: string,
  input: Pick<
    BusinessSettings,
    'businessName' | 'address' | 'phone' | 'email' | 'invoicePrefix' | 'currencySymbol' | 'currencyCode'
  >
): Promise<void> {
  const path = `settings/${uid}`;
  try {
    const ref = doc(db, 'settings', uid);
    await updateDoc(ref, {
      businessName: sanitizeText(input.businessName, 120) || 'Netzone',
      address: sanitizeText(input.address, 300),
      phone: sanitizeText(input.phone, 25),
      email: sanitizeText(input.email, 120),
      invoicePrefix:
        sanitizeText(input.invoicePrefix, 15).toUpperCase() || 'NZ',
      currencySymbol: sanitizeText(input.currencySymbol, 5) || '₹',
      currencyCode: sanitizeText(input.currencyCode, 5).toUpperCase() || 'INR',
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export async function updateBusinessLogo(
  uid: string,
  input: {
    logoUrl: string;
    logoWhiteUrl: string;
  }
): Promise<void> {
  const logoUrl = (input.logoUrl || '').trim();
  const logoWhiteUrl = (input.logoWhiteUrl || '').trim();
  if (logoUrl.length > 350000 || logoWhiteUrl.length > 350000) {
    throw new Error('Logo image exceeds cloud storage size limit. Please upload a smaller image.');
  }

  const path = `settings/${uid}`;
  try {
    const ref = doc(db, 'settings', uid);
    await updateDoc(ref, {
      logoUrl,
      logoWhiteUrl,
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export async function updateBusinessSignature(
  uid: string,
  input: {
    signatureUrl: string;
    signatoryName: string;
    signatoryDesignation: string;
  }
): Promise<void> {
  const signatureUrl = (input.signatureUrl || '').trim();
  if (signatureUrl.length > 150000) {
    throw new Error(
      'Signature image exceeds cloud storage size limit. Please upload a smaller image.'
    );
  }

  const path = `settings/${uid}`;
  try {
    const ref = doc(db, 'settings', uid);
    await updateDoc(ref, {
      signatureUrl,
      signatoryName: sanitizeText(input.signatoryName, 100),
      signatoryDesignation: sanitizeText(input.signatoryDesignation, 100),
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export async function updateSignatoryInfo(
  uid: string,
  input: {
    signatoryName: string;
    signatoryDesignation: string;
  }
): Promise<void> {
  const path = `settings/${uid}`;
  try {
    const ref = doc(db, 'settings', uid);
    await updateDoc(ref, {
      signatoryName: sanitizeText(input.signatoryName, 100),
      signatoryDesignation: sanitizeText(input.signatoryDesignation, 100),
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export async function updateBankDetails(
  uid: string,
  input: {
    showBankDetailsOnInvoice: boolean;
    bankAccountHolder: string;
    bankName: string;
    bankBranchName: string;
    bankAccountNumber: string;
    bankIfscCode: string;
    bankUpiId: string;
  }
): Promise<void> {
  const path = `settings/${uid}`;
  try {
    const ref = doc(db, 'settings', uid);
    await updateDoc(ref, {
      showBankDetailsOnInvoice: Boolean(input.showBankDetailsOnInvoice),
      bankAccountHolder: sanitizeText(input.bankAccountHolder, 120),
      bankName: sanitizeText(input.bankName, 120),
      bankBranchName: sanitizeText(input.bankBranchName, 120),
      bankAccountNumber: sanitizeText(input.bankAccountNumber, 30),
      bankIfscCode: sanitizeText(input.bankIfscCode, 20).toUpperCase(),
      bankUpiId: sanitizeText(input.bankUpiId, 120),
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export async function updatePaymentQrSettings(
  uid: string,
  input: {
    showQrOnInvoice: boolean;
    qrCodeUrl: string;
    qrCodeMode: 'uploaded' | 'generated' | '';
    qrUpiId: string;
    qrPayeeName: string;
  }
): Promise<void> {
  const qrCodeUrl = (input.qrCodeUrl || '').trim();
  if (qrCodeUrl.length > 150000) {
    throw new Error(
      'QR code image exceeds cloud storage size limit. Please upload a smaller image.'
    );
  }

  const path = `settings/${uid}`;
  try {
    const ref = doc(db, 'settings', uid);
    await updateDoc(ref, {
      showQrOnInvoice: Boolean(input.showQrOnInvoice),
      qrCodeUrl,
      qrCodeMode: input.qrCodeMode,
      qrUpiId: sanitizeText(input.qrUpiId, 120),
      qrPayeeName: sanitizeText(input.qrPayeeName, 120),
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export function subscribeToSettings(
  uid: string,
  onData: (settings: BusinessSettings) => void,
  onError?: (err: unknown) => void
): Unsubscribe {
  const path = `settings/${uid}`;
  return onSnapshot(
    doc(db, 'settings', uid),
    (snap) => {
      if (snap.exists()) {
        const data = snap.data() as BusinessSettings;
        onData({
          ...data,
          businessName: normalizeBusinessName(data.businessName),
        });
      }
    },
    (err) => {
      if (onError) {
        onError(err);
      } else {
        handleFirestoreError(err, OperationType.GET, path);
      }
    }
  );
}

export function subscribeToCollection<T extends { id: string }>(
  collectionName: string,
  uid: string,
  onData: (items: T[]) => void,
  onError?: (err: unknown) => void
): Unsubscribe {
  const q = query(collection(db, collectionName), where('ownerId', '==', uid));
  return onSnapshot(
    q,
    (snapshot) => {
      const rows = snapshot.docs.map((d) => ({
        id: d.id,
        ...(d.data() as Omit<T, 'id'>),
      })) as T[];
      onData(rows);
    },
    (err) => {
      if (onError) {
        onError(err);
      } else {
        handleFirestoreError(err, OperationType.LIST, collectionName);
      }
    }
  );
}

// --- Customers ---

export async function saveCustomer(
  uid: string,
  data: {
    id?: string;
    name: string;
    phone: string;
    address: string;
    pincode: string;
    notes: string;
  }
): Promise<string> {
  if (!uid || !BLUEPRINT_LIMITS.idPattern.test(uid)) {
    throw new Error('Invalid authenticated user ID.');
  }
  const name = sanitizeText(data.name, BLUEPRINT_LIMITS.maxName);
  const phone = sanitizeText(data.phone, BLUEPRINT_LIMITS.maxPhone);
  const address = sanitizeText(data.address, BLUEPRINT_LIMITS.maxAddress);
  const pincode = sanitizeText(data.pincode, 6);
  const notes = sanitizeText(data.notes, BLUEPRINT_LIMITS.maxNotes);

  if (!name || phone.length < 5 || !address || !BLUEPRINT_LIMITS.pincodePattern.test(pincode)) {
    throw new Error('Please fill valid customer name, phone (min 5 chars), address, and 6-digit pincode.');
  }

  if (data.id) {
    if (!BLUEPRINT_LIMITS.idPattern.test(data.id)) {
      throw new Error('Invalid customer ID.');
    }
    const path = `customers/${data.id}`;
    try {
      await updateDoc(doc(db, 'customers', data.id), {
        name,
        phone,
        address,
        pincode,
        notes,
        updatedAt: serverTimestamp(),
      });
      return data.id;
    } catch (error) {
      handleFirestoreError(error, OperationType.UPDATE, path);
    }
  } else {
    const ref = doc(collection(db, 'customers'));
    const path = `customers/${ref.id}`;
    try {
      await setDoc(ref, {
        ownerId: uid,
        name,
        phone,
        address,
        pincode,
        notes,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      return ref.id;
    } catch (error) {
      handleFirestoreError(error, OperationType.CREATE, path);
    }
  }
}

export async function deleteCustomer(customerId: string): Promise<void> {
  const path = `customers/${customerId}`;
  try {
    await deleteDoc(doc(db, 'customers', customerId));
  } catch (error) {
    handleFirestoreError(error, OperationType.DELETE, path);
  }
}

// --- Normal Invoices & Subcollection Line Items ---

function toInvoiceLockId(invoiceNumber: string): string {
  return (
    invoiceNumber
      .trim()
      .toUpperCase()
      .replace(/[^A-Z0-9_-]/g, '_')
      .slice(0, 100) || 'INV'
  );
}

export async function getInvoiceItems(
  uid: string,
  invoice: Invoice
): Promise<InvoiceItem[]> {
  const path = `invoices/${invoice.id}/items`;
  try {
    const q = query(
      collection(db, 'invoices', invoice.id, 'items'),
      where('ownerId', '==', uid)
    );
    const snap = await getDocs(q);
    if (!snap.empty) {
      return snap.docs
        .map((d) => {
          const data = d.data() as Record<string, unknown>;
          const sqFeetVal = Number(data.sqFeet ?? data.quantity) || 0;
          return {
            id: d.id,
            order: Number(data.order) || 0,
            description: String(data.description || ''),
            sqFeet: sqFeetVal,
            unit: String(data.unit || 'sq ft'),
            unitPrice: Number(data.unitPrice) || 0,
            lineTotal: Number(data.lineTotal) || 0,
          };
        })
        .sort((a, b) => (a.order ?? 0) - (b.order ?? 0));
    }
    if (Array.isArray(invoice.items) && invoice.items.length > 0) {
      return invoice.items.map((it, idx) => ({
        order: idx,
        description: it.description,
        sqFeet: Number(it.sqFeet ?? it.quantity) || 0,
        unit: it.unit || 'sq ft',
        unitPrice: it.unitPrice,
        lineTotal: it.lineTotal,
      }));
    }
    return [];
  } catch (error) {
    handleFirestoreError(error, OperationType.LIST, path);
  }
}

export interface CreateNormalInvoicePayload {
  clientDraftId?: string;
  invoiceNumber: string;
  invoicePrefix: string;
  autoAssignIfDuplicate: boolean;
  date: string;
  customerId: string;
  customerName: string;
  customerPhone: string;
  customerAddress: string;
  customerPincode: string;
  saveToCustomers?: boolean;
  workSiteAddress: string;
  items: InvoiceItem[];
  discount: number;
  labourCharges: number;
  transportCharges: number;
  advancePaid: number;
  advanceMethod: PaymentMethod;
  advanceReference: string;
  notes: string;
}

function validateInvoiceInputs(payload: {
  date: string;
  customerName: string;
  customerPhone: string;
  customerAddress: string;
  customerPincode: string;
  workSiteAddress: string;
  items: InvoiceItem[];
  discount: number;
  labourCharges: number;
  transportCharges: number;
}) {
  const date = sanitizeText(payload.date, 10);
  if (!BLUEPRINT_LIMITS.datePattern.test(date)) {
    throw new Error('Invoice date must be in YYYY-MM-DD format.');
  }

  const customerName = sanitizeText(payload.customerName, BLUEPRINT_LIMITS.maxName);
  const customerPhone = sanitizeText(payload.customerPhone, BLUEPRINT_LIMITS.maxPhone);
  const customerAddress = sanitizeText(payload.customerAddress, BLUEPRINT_LIMITS.maxAddress);
  const customerPincode = sanitizeText(payload.customerPincode, 6);
  const workSiteAddress = sanitizeText(payload.workSiteAddress, BLUEPRINT_LIMITS.maxAddress);

  if (!customerName || customerPhone.length < 5 || !customerAddress) {
    throw new Error('Customer name, phone (min 5 chars), and address are required.');
  }
  if (customerPincode && !BLUEPRINT_LIMITS.pincodePattern.test(customerPincode)) {
    throw new Error('Pincode must be 6 digits (or leave blank).');
  }
  if (!Array.isArray(payload.items) || payload.items.length === 0) {
    throw new Error('At least one product line item is required.');
  }
  for (const item of payload.items) {
    const qty = Number(item.sqFeet ?? item.quantity ?? 0);
    const rate = Number(item.unitPrice ?? 0);
    if (!sanitizeText(item.description, 200)) {
      throw new Error('Each line item must include a material/product description.');
    }
    if (!Number.isFinite(qty) || qty <= 0) {
      throw new Error('Each line item quantity / Sq. Feet must be greater than zero.');
    }
    if (!Number.isFinite(rate) || rate < 0) {
      throw new Error('Each line item unit price must be zero or greater.');
    }
  }
  if (
    !Number.isFinite(payload.discount) ||
    payload.discount < 0 ||
    !Number.isFinite(payload.labourCharges) ||
    payload.labourCharges < 0 ||
    !Number.isFinite(payload.transportCharges) ||
    payload.transportCharges < 0
  ) {
    throw new Error('Discount and extra charges must be valid non-negative numbers.');
  }

  return {
    date,
    customerName,
    customerPhone,
    customerAddress,
    customerPincode,
    workSiteAddress,
  };
}

export async function createNormalInvoice(
  uid: string,
  payload: CreateNormalInvoicePayload
): Promise<{ invoiceId: string; invoiceNumber: string; customerId: string }> {
  if (!uid || !BLUEPRINT_LIMITS.idPattern.test(uid)) {
    throw new Error('Invalid authenticated user ID.');
  }

  const clean = validateInvoiceInputs(payload);
  if (!Number.isFinite(payload.advancePaid) || payload.advancePaid < 0) {
    throw new Error('Advance paid must be a valid non-negative number.');
  }
  if (!PAYMENT_METHODS.includes(payload.advanceMethod)) {
    throw new Error('Invalid advance payment method.');
  }

  const advance = Math.max(0, round2(payload.advancePaid));
  const calc = calculateInvoiceTotals(
    payload.items,
    payload.discount,
    advance,
    payload.labourCharges,
    payload.transportCharges
  );

  if (toMinorUnits(payload.discount) > toMinorUnits(calc.subtotal)) {
    throw new Error('Discount cannot exceed the invoice subtotal.');
  }
  if (toMinorUnits(advance) > toMinorUnits(calc.total)) {
    throw new Error('Advance paid cannot exceed the invoice Grand Total.');
  }

  const requestedDraftId = payload.clientDraftId?.trim();
  const invoiceRef =
    requestedDraftId && BLUEPRINT_LIMITS.idPattern.test(requestedDraftId)
      ? doc(db, 'invoices', requestedDraftId)
      : doc(collection(db, 'invoices'));
  const settingsRef = doc(db, 'settings', uid);

  const TX_ITEM_LIMIT = 400;
  const txItems = calc.items.slice(0, TX_ITEM_LIMIT);
  const overflowItems = calc.items.slice(TX_ITEM_LIMIT);

  try {
    const result = await runTransaction(db, async (tx) => {
      // Idempotency check: prevent duplicate invoices on repeated button clicks or retries
      const existingInvoiceSnap = await tx.get(invoiceRef);
      if (existingInvoiceSnap.exists()) {
        const existingData = existingInvoiceSnap.data() as Partial<Invoice>;
        if (existingData.ownerId === uid) {
          return {
            invoiceId: invoiceRef.id,
            invoiceNumber: String(existingData.invoiceNumber || payload.invoiceNumber),
            customerId: String(existingData.customerId || ''),
            alreadyExisted: true,
          };
        }
        throw new Error('Invoice ID conflict detected. Please try creating the invoice again.');
      }

      const settingsSnap = await tx.get(settingsRef);
      const currentSeq = settingsSnap.exists()
        ? Math.max(1, Number(settingsSnap.data().nextInvoiceSeq) || 1)
        : 1;

      let chosenNumber =
        sanitizeText(payload.invoiceNumber, BLUEPRINT_LIMITS.maxInvoiceNumber) ||
        generateInvoiceNumber(payload.invoicePrefix, currentSeq, clean.date);
      let lockId = toInvoiceLockId(chosenNumber);
      let lockRef = doc(db, 'settings', uid, 'invoiceNumbers', lockId);
      const lockSnap = await tx.get(lockRef);

      let nextSeqToStore = currentSeq + 1;

      if (lockSnap.exists()) {
        if (!payload.autoAssignIfDuplicate) {
          throw new Error(
            `Invoice number "${chosenNumber}" already exists. Please enter a unique invoice number.`
          );
        }
        let probeSeq = currentSeq;
        let foundFree = false;
        for (let attempt = 0; attempt < 50; attempt++) {
          const candidate = generateInvoiceNumber(
            payload.invoicePrefix,
            probeSeq,
            clean.date
          );
          const candidateLockRef = doc(
            db,
            'settings',
            uid,
            'invoiceNumbers',
            toInvoiceLockId(candidate)
          );
          const probeSnap = await tx.get(candidateLockRef);
          if (!probeSnap.exists()) {
            chosenNumber = candidate;
            lockId = toInvoiceLockId(candidate);
            lockRef = candidateLockRef;
            nextSeqToStore = probeSeq + 1;
            foundFree = true;
            break;
          }
          probeSeq++;
        }
        if (!foundFree) {
          throw new Error('Unable to allocate a unique invoice number. Please enter one manually.');
        }
      }

      let finalCustomerId = sanitizeText(payload.customerId, 128);
      if (finalCustomerId) {
        if (!BLUEPRINT_LIMITS.idPattern.test(finalCustomerId)) {
          throw new Error('Invalid customer reference ID.');
        }
        const custSnap = await tx.get(doc(db, 'customers', finalCustomerId));
        if (!custSnap.exists() || custSnap.data().ownerId !== uid) {
          throw new Error('Selected customer record could not be verified in Cloud Firestore.');
        }
      }

      if (
        !finalCustomerId &&
        payload.saveToCustomers &&
        BLUEPRINT_LIMITS.pincodePattern.test(clean.customerPincode)
      ) {
        const custRef = doc(collection(db, 'customers'));
        finalCustomerId = custRef.id;
        tx.set(custRef, {
          ownerId: uid,
          name: clean.customerName,
          phone: clean.customerPhone,
          address: clean.customerAddress,
          pincode: clean.customerPincode,
          notes: '',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      }

      tx.set(lockRef, {
        ownerId: uid,
        invoiceId: invoiceRef.id,
        invoiceNumber: chosenNumber,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });

      tx.set(invoiceRef, {
        ownerId: uid,
        invoiceNumber: chosenNumber,
        date: clean.date,
        customerId: finalCustomerId,
        customerName: clean.customerName,
        customerPhone: clean.customerPhone,
        customerAddress: clean.customerAddress,
        customerPincode: clean.customerPincode,
        workSiteAddress: clean.workSiteAddress,
        itemCount: calc.items.length,
        subtotal: calc.subtotal,
        discount: calc.discount,
        labourCharges: calc.labourCharges,
        transportCharges: calc.transportCharges,
        total: calc.total,
        advancePaid: advance,
        paidAmount: calc.paidAmount,
        balanceDue: calc.balanceDue,
        paymentStatus: calc.paymentStatus,
        status: 'active',
        voidReason: '',
        notes: sanitizeText(payload.notes, BLUEPRINT_LIMITS.maxNotes),
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });

      for (const item of txItems) {
        const itemRef = doc(collection(db, 'invoices', invoiceRef.id, 'items'));
        tx.set(itemRef, {
          ownerId: uid,
          invoiceId: invoiceRef.id,
          order: item.order ?? 0,
          description: item.description,
          unit: item.unit || 'sq ft',
          quantity: item.sqFeet,
          unitPrice: item.unitPrice,
          lineTotal: item.lineTotal,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      }

      if (advance > 0) {
        const paymentRef = doc(collection(db, 'payments'));
        tx.set(paymentRef, {
          ownerId: uid,
          invoiceId: invoiceRef.id,
          invoiceNumber: chosenNumber,
          customerId: finalCustomerId,
          customerName: clean.customerName,
          date: clean.date,
          amount: advance,
          method: payload.advanceMethod,
          isAdvance: true,
          reference: sanitizeText(payload.advanceReference, BLUEPRINT_LIMITS.maxReference),
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      }

      if (settingsSnap.exists()) {
        tx.update(settingsRef, {
          nextInvoiceSeq: nextSeqToStore,
          updatedAt: serverTimestamp(),
        });
      }

      return {
        invoiceId: invoiceRef.id,
        invoiceNumber: chosenNumber,
        customerId: finalCustomerId,
        alreadyExisted: false,
      };
    });

    if (!result.alreadyExisted) {
      // Write any overflow line items (>400) in chunked batches of 450
      for (let i = 0; i < overflowItems.length; i += 450) {
        const chunk = overflowItems.slice(i, i + 450);
        const batch = writeBatch(db);
        for (const item of chunk) {
          const itemRef = doc(collection(db, 'invoices', result.invoiceId, 'items'));
          batch.set(itemRef, {
            ownerId: uid,
            invoiceId: result.invoiceId,
            order: item.order ?? 0,
            description: item.description,
            unit: item.unit || 'sq ft',
            quantity: item.sqFeet,
            unitPrice: item.unitPrice,
            lineTotal: item.lineTotal,
            createdAt: serverTimestamp(),
            updatedAt: serverTimestamp(),
          });
        }
        await batch.commit();
      }
    }

    return {
      invoiceId: result.invoiceId,
      invoiceNumber: result.invoiceNumber,
      customerId: result.customerId,
    };
  } catch (error) {
    if (
      error instanceof Error &&
      (error.message.includes('already exists') ||
        error.message.includes('verified in Cloud Firestore') ||
        error.message.includes('allocate a unique invoice number') ||
        error.message.includes('Invoice ID conflict'))
    ) {
      throw error;
    }
    handleFirestoreError(error, OperationType.WRITE, `invoices/${invoiceRef.id}`);
  }
}

export async function updateNormalInvoice(
  uid: string,
  invoice: Invoice,
  payload: {
    date: string;
    customerId: string;
    customerName: string;
    customerPhone: string;
    customerAddress: string;
    customerPincode: string;
    workSiteAddress: string;
    items: InvoiceItem[];
    discount: number;
    labourCharges: number;
    transportCharges: number;
    notes: string;
  }
): Promise<void> {
  if (!uid || !BLUEPRINT_LIMITS.idPattern.test(uid)) {
    throw new Error('Invalid authenticated user ID.');
  }
  if (invoice.status === 'voided') {
    throw new Error('Voided invoices cannot be edited.');
  }

  const clean = validateInvoiceInputs(payload);
  const path = `invoices/${invoice.id}`;

  try {
    const existingItemsSnap = await getDocs(
      query(collection(db, 'invoices', invoice.id, 'items'), where('ownerId', '==', uid))
    );

    const invoiceRef = doc(db, 'invoices', invoice.id);
    const requestedCustomerId = sanitizeText(payload.customerId, 128);
    if (requestedCustomerId && !BLUEPRINT_LIMITS.idPattern.test(requestedCustomerId)) {
      throw new Error('Invalid customer reference ID.');
    }

    const previewCalc = calculateInvoiceTotals(
      payload.items,
      payload.discount,
      0,
      payload.labourCharges,
      payload.transportCharges
    );
    if (toMinorUnits(payload.discount) > toMinorUnits(previewCalc.subtotal)) {
      throw new Error('Discount cannot exceed the invoice subtotal.');
    }

    const totalOpsInsideTx = 1 + existingItemsSnap.size + previewCalc.items.length;

    const liveCalc = await runTransaction(db, async (tx) => {
      const liveSnap = await tx.get(invoiceRef);
      if (!liveSnap.exists()) {
        throw new Error('Invoice record no longer exists.');
      }
      const liveData = liveSnap.data() as Partial<Invoice>;
      if (liveData.ownerId !== uid) {
        throw new Error('You do not have permission to edit this invoice.');
      }
      if (liveData.status === 'voided') {
        throw new Error('Voided invoices cannot be edited.');
      }

      if (requestedCustomerId && requestedCustomerId !== (liveData.customerId || '')) {
        const custSnap = await tx.get(doc(db, 'customers', requestedCustomerId));
        if (!custSnap.exists() || custSnap.data().ownerId !== uid) {
          throw new Error('Selected customer record could not be verified in Cloud Firestore.');
        }
      }

      const livePaidAmount = round2(Number(liveData.paidAmount) || 0);
      const liveAdvancePaid = round2(Number(liveData.advancePaid) || 0);
      const calc = calculateInvoiceTotals(
        payload.items,
        payload.discount,
        livePaidAmount,
        payload.labourCharges,
        payload.transportCharges
      );

      if (toMinorUnits(calc.total) < toMinorUnits(livePaidAmount)) {
        throw new Error(
          `Invoice Grand Total (${calc.total.toFixed(2)}) cannot be less than already-collected payments (${livePaidAmount.toFixed(2)}).`
        );
      }

      const updatePayload: Record<string, unknown> = {
        date: clean.date,
        customerId: requestedCustomerId,
        customerName: clean.customerName,
        customerPhone: clean.customerPhone,
        customerAddress: clean.customerAddress,
        customerPincode: clean.customerPincode,
        workSiteAddress: clean.workSiteAddress,
        itemCount: calc.items.length,
        subtotal: calc.subtotal,
        discount: calc.discount,
        labourCharges: calc.labourCharges,
        transportCharges: calc.transportCharges,
        total: calc.total,
        advancePaid: liveAdvancePaid,
        paidAmount: calc.paidAmount,
        balanceDue: calc.balanceDue,
        paymentStatus: calc.paymentStatus,
        status: 'active',
        voidReason: '',
        notes: sanitizeText(payload.notes, BLUEPRINT_LIMITS.maxNotes),
        updatedAt: serverTimestamp(),
      };

      if ('items' in liveData && liveData.items !== undefined) {
        updatePayload.items = deleteField();
      }

      tx.update(invoiceRef, updatePayload);

      if (totalOpsInsideTx <= 400) {
        existingItemsSnap.docs.forEach((d) => tx.delete(d.ref));
        for (const item of calc.items) {
          const itemRef = doc(collection(db, 'invoices', invoice.id, 'items'));
          tx.set(itemRef, {
            ownerId: uid,
            invoiceId: invoice.id,
            order: item.order ?? 0,
            description: item.description,
            unit: item.unit || 'sq ft',
            quantity: item.sqFeet,
            unitPrice: item.unitPrice,
            lineTotal: item.lineTotal,
            createdAt: serverTimestamp(),
            updatedAt: serverTimestamp(),
          });
        }
      }

      return calc;
    });

    if (totalOpsInsideTx > 400) {
      const oldRefs = existingItemsSnap.docs.map((d) => d.ref);
      for (let i = 0; i < oldRefs.length; i += 450) {
        const batch = writeBatch(db);
        oldRefs.slice(i, i + 450).forEach((r) => batch.delete(r));
        await batch.commit();
      }
      for (let i = 0; i < liveCalc.items.length; i += 450) {
        const batch = writeBatch(db);
        liveCalc.items.slice(i, i + 450).forEach((item) => {
          const itemRef = doc(collection(db, 'invoices', invoice.id, 'items'));
          batch.set(itemRef, {
            ownerId: uid,
            invoiceId: invoice.id,
            order: item.order ?? 0,
            description: item.description,
            unit: item.unit || 'sq ft',
            quantity: item.sqFeet,
            unitPrice: item.unitPrice,
            lineTotal: item.lineTotal,
            createdAt: serverTimestamp(),
            updatedAt: serverTimestamp(),
          });
        });
        await batch.commit();
      }
    }
  } catch (error) {
    if (
      error instanceof Error &&
      (error.message.includes('cannot be less than') ||
        error.message.includes('Voided invoices') ||
        error.message.includes('verified in Cloud Firestore') ||
        error.message.includes('no longer exists'))
    ) {
      throw error;
    }
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export async function voidNormalInvoice(
  invoiceId: string,
  voidReason: string
): Promise<void> {
  const path = `invoices/${invoiceId}`;
  try {
    await updateDoc(doc(db, 'invoices', invoiceId), {
      status: 'voided',
      voidReason: sanitizeText(voidReason, 300) || 'Voided by user',
      updatedAt: serverTimestamp(),
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.UPDATE, path);
  }
}

export async function deleteInvoiceAndPayments(
  uid: string,
  invoice: Invoice,
  linkedPayments: Payment[]
): Promise<void> {
  const path = `invoices/${invoice.id}`;
  try {
    const [subItemsSnap, ownerPaymentsSnap] = await Promise.all([
      getDocs(
        query(collection(db, 'invoices', invoice.id, 'items'), where('ownerId', '==', uid))
      ),
      getDocs(query(collection(db, 'payments'), where('ownerId', '==', uid))),
    ]);

    const paymentIds = new Set<string>(linkedPayments.map((p) => p.id));
    ownerPaymentsSnap.docs.forEach((d) => {
      if ((d.data() as Partial<Payment>).invoiceId === invoice.id) {
        paymentIds.add(d.id);
      }
    });

    const lockRef = doc(
      db,
      'settings',
      uid,
      'invoiceNumbers',
      toInvoiceLockId(invoice.invoiceNumber)
    );

    const refsToDelete = [
      ...subItemsSnap.docs.map((d) => d.ref),
      ...Array.from(paymentIds).map((pid) => doc(db, 'payments', pid)),
      lockRef,
      doc(db, 'invoices', invoice.id),
    ];

    for (let i = 0; i < refsToDelete.length; i += 450) {
      const batch = writeBatch(db);
      refsToDelete.slice(i, i + 450).forEach((r) => batch.delete(r));
      await batch.commit();
    }
  } catch (error) {
    handleFirestoreError(error, OperationType.DELETE, path);
  }
}

// --- Payments ---

export async function recordInvoicePayment(
  uid: string,
  invoice: Invoice,
  _allPaymentsForInvoice: Payment[],
  payload: {
    clientPaymentId?: string;
    date: string;
    amount: number;
    method: PaymentMethod;
    isAdvance: boolean;
    reference: string;
  }
): Promise<void> {
  if (!uid || !BLUEPRINT_LIMITS.idPattern.test(uid)) {
    throw new Error('Invalid authenticated user ID.');
  }
  if (!BLUEPRINT_LIMITS.datePattern.test(sanitizeText(payload.date, 10))) {
    throw new Error('Payment date must be in YYYY-MM-DD format.');
  }
  if (!PAYMENT_METHODS.includes(payload.method)) {
    throw new Error('Invalid payment method.');
  }
  if (!Number.isFinite(payload.amount)) {
    throw new Error('Invalid payment amount.');
  }
  const amount = round2(payload.amount);
  const amountMinor = toMinorUnits(amount);
  if (amountMinor <= 0) {
    throw new Error('Payment amount must be greater than zero.');
  }

  const requestedPaymentId = payload.clientPaymentId?.trim();
  const paymentRef =
    requestedPaymentId && BLUEPRINT_LIMITS.idPattern.test(requestedPaymentId)
      ? doc(db, 'payments', requestedPaymentId)
      : doc(collection(db, 'payments'));
  const invoiceRef = doc(db, 'invoices', invoice.id);

  try {
    await runTransaction(db, async (tx) => {
      const existingPaymentSnap = await tx.get(paymentRef);
      if (existingPaymentSnap.exists()) {
        const existingData = existingPaymentSnap.data() as Partial<Payment>;
        if (existingData.ownerId === uid) {
          return;
        }
        throw new Error('Payment ID conflict detected. Please try recording again.');
      }

      const invoiceSnap = await tx.get(invoiceRef);
      if (!invoiceSnap.exists()) {
        throw new Error('Target invoice no longer exists in Cloud Firestore.');
      }
      const invData = invoiceSnap.data() as Partial<Invoice>;
      if (invData.ownerId !== uid) {
        throw new Error('You do not have permission to update this invoice.');
      }
      if (invData.status === 'voided') {
        throw new Error('Cannot record payments on a voided invoice.');
      }

      const liveTotalMinor = Math.max(0, toMinorUnits(Number(invData.total) || 0));
      const livePaidMinor = Math.max(0, toMinorUnits(Number(invData.paidAmount) || 0));
      const remainingMinor = Math.max(0, liveTotalMinor - livePaidMinor);

      if (amountMinor > remainingMinor + 1) {
        throw new Error(
          `Payment exceeds remaining balance due (${fromMinorUnits(remainingMinor).toFixed(2)}).`
        );
      }

      const newPaidMinor = livePaidMinor + amountMinor;
      const newBalanceMinor = Math.max(0, liveTotalMinor - newPaidMinor);
      const paymentStatus =
        liveTotalMinor === 0 || newBalanceMinor === 0
          ? 'paid'
          : newPaidMinor > 0
          ? 'partial'
          : 'unpaid';

      tx.set(paymentRef, {
        ownerId: uid,
        invoiceId: invoice.id,
        invoiceNumber: String(invData.invoiceNumber || invoice.invoiceNumber),
        customerId: String(invData.customerId || ''),
        customerName: String(invData.customerName || invoice.customerName),
        date: sanitizeText(payload.date, 10),
        amount,
        method: payload.method,
        isAdvance: Boolean(payload.isAdvance),
        reference: sanitizeText(payload.reference, BLUEPRINT_LIMITS.maxReference),
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });

      tx.update(invoiceRef, {
        paidAmount: fromMinorUnits(newPaidMinor),
        balanceDue: fromMinorUnits(newBalanceMinor),
        paymentStatus,
        updatedAt: serverTimestamp(),
      });
    });
  } catch (error) {
    if (
      error instanceof Error &&
      (error.message.includes('exceeds remaining balance') ||
        error.message.includes('voided invoice') ||
        error.message.includes('no longer exists') ||
        error.message.includes('conflict detected'))
    ) {
      throw error;
    }
    handleFirestoreError(error, OperationType.WRITE, `payments/${paymentRef.id}`);
  }
}

export async function deletePaymentAndRecalculate(
  payment: Payment,
  _invoice: Invoice | undefined,
  _allPaymentsForInvoice: Payment[]
): Promise<void> {
  const paymentRef = doc(db, 'payments', payment.id);
  const invoiceRef = doc(db, 'invoices', payment.invoiceId);

  try {
    await runTransaction(db, async (tx) => {
      const paymentSnap = await tx.get(paymentRef);
      if (!paymentSnap.exists()) {
        return;
      }
      const pData = paymentSnap.data() as Partial<Payment>;
      const deletedMinor = Math.max(0, toMinorUnits(Number(pData.amount ?? payment.amount) || 0));

      const invoiceSnap = payment.invoiceId ? await tx.get(invoiceRef) : null;

      tx.delete(paymentRef);

      if (invoiceSnap && invoiceSnap.exists()) {
        const invData = invoiceSnap.data() as Partial<Invoice>;
        if (invData.status !== 'voided') {
          const liveTotalMinor = Math.max(0, toMinorUnits(Number(invData.total) || 0));
          const livePaidMinor = Math.max(0, toMinorUnits(Number(invData.paidAmount) || 0));
          const remainingPaidMinor = Math.max(0, livePaidMinor - deletedMinor);
          const balanceMinor = Math.max(0, liveTotalMinor - remainingPaidMinor);
          const paymentStatus =
            liveTotalMinor === 0 || balanceMinor === 0
              ? 'paid'
              : remainingPaidMinor > 0
              ? 'partial'
              : 'unpaid';

          tx.update(invoiceRef, {
            paidAmount: fromMinorUnits(remainingPaidMinor),
            balanceDue: fromMinorUnits(balanceMinor),
            paymentStatus,
            updatedAt: serverTimestamp(),
          });
        }
      }
    });
  } catch (error) {
    handleFirestoreError(error, OperationType.DELETE, `payments/${payment.id}`);
  }
}

// --- Material Cost Calculator (Job Costings) ---

export async function saveJobCosting(
  uid: string,
  data: {
    id?: string;
    jobTitle: string;
    date: string;
    customerId: string;
    customerName: string;
    invoiceId: string;
    invoiceNumber: string;
    estimatedSellingPrice: number;
    materials: JobCosting['materials'];
    labourCost: number;
    transportCost: number;
    installationCost: number;
    otherJobCost: number;
    notes: string;
  }
): Promise<string> {
  if (!uid || !BLUEPRINT_LIMITS.idPattern.test(uid)) {
    throw new Error('Invalid authenticated user ID.');
  }
  const jobTitle = sanitizeText(data.jobTitle, BLUEPRINT_LIMITS.maxTitle);
  const date = sanitizeText(data.date, 10);
  if (!jobTitle || !Array.isArray(data.materials) || data.materials.length === 0) {
    throw new Error('Job title and at least one material line are required.');
  }
  if (!BLUEPRINT_LIMITS.datePattern.test(date)) {
    throw new Error('Job date must be in YYYY-MM-DD format.');
  }
  if (data.materials.length > BLUEPRINT_LIMITS.maxItems) {
    throw new Error(`Maximum ${BLUEPRINT_LIMITS.maxItems} material lines allowed.`);
  }
  for (const mat of data.materials) {
    if (!MATERIAL_CATEGORIES.includes(mat.category)) {
      throw new Error('Invalid material category selected.');
    }
    if (!sanitizeText(mat.name, 120) || !Number.isFinite(mat.quantity) || mat.quantity <= 0) {
      throw new Error('Each material line needs a name and positive quantity.');
    }
    if (!Number.isFinite(mat.unitCost) || mat.unitCost < 0) {
      throw new Error('Material unit cost must be zero or greater.');
    }
  }

  const calc = calculateJobCostingTotals(
    data.materials,
    data.labourCost,
    data.transportCost,
    data.installationCost,
    data.otherJobCost,
    data.estimatedSellingPrice
  );

  const payload = {
    jobTitle,
    date,
    customerId: sanitizeText(data.customerId, 128),
    customerName: sanitizeText(data.customerName, BLUEPRINT_LIMITS.maxName),
    invoiceId: sanitizeText(data.invoiceId, 128),
    invoiceNumber: sanitizeText(data.invoiceNumber, BLUEPRINT_LIMITS.maxInvoiceNumber),
    estimatedSellingPrice: calc.estimatedSellingPrice,
    materials: calc.materials,
    totalMaterialCost: calc.totalMaterialCost,
    labourCost: calc.labourCost,
    transportCost: calc.transportCost,
    installationCost: calc.installationCost,
    otherJobCost: calc.otherJobCost,
    totalJobCost: calc.totalJobCost,
    estimatedProfit: calc.estimatedProfit,
    notes: sanitizeText(data.notes, BLUEPRINT_LIMITS.maxNotes),
    updatedAt: serverTimestamp(),
  };

  if (data.id) {
    const path = `jobCostings/${data.id}`;
    try {
      await updateDoc(doc(db, 'jobCostings', data.id), payload);
      return data.id;
    } catch (error) {
      handleFirestoreError(error, OperationType.UPDATE, path);
    }
  } else {
    const ref = doc(collection(db, 'jobCostings'));
    const path = `jobCostings/${ref.id}`;
    try {
      await setDoc(ref, {
        ownerId: uid,
        ...payload,
        createdAt: serverTimestamp(),
      });
      return ref.id;
    } catch (error) {
      handleFirestoreError(error, OperationType.CREATE, path);
    }
  }
}

export async function deleteJobCosting(jobId: string): Promise<void> {
  const path = `jobCostings/${jobId}`;
  try {
    await deleteDoc(doc(db, 'jobCostings', jobId));
  } catch (error) {
    handleFirestoreError(error, OperationType.DELETE, path);
  }
}

// --- Operating Expenses ---

export async function saveExpense(
  uid: string,
  data: {
    id?: string;
    date: string;
    category: Expense['category'];
    description: string;
    amount: number;
    paymentMode: Expense['paymentMode'];
  }
): Promise<string> {
  if (!uid || !BLUEPRINT_LIMITS.idPattern.test(uid)) {
    throw new Error('Invalid authenticated user ID.');
  }
  const date = sanitizeText(data.date, 10);
  const description = sanitizeText(data.description, BLUEPRINT_LIMITS.maxDescription);
  if (!BLUEPRINT_LIMITS.datePattern.test(date)) {
    throw new Error('Expense date must be in YYYY-MM-DD format.');
  }
  if (!EXPENSE_CATEGORIES.includes(data.category)) {
    throw new Error('Invalid expense category.');
  }
  if (!EXPENSE_PAYMENT_MODES.includes(data.paymentMode)) {
    throw new Error('Invalid expense payment mode.');
  }
  if (!Number.isFinite(data.amount)) {
    throw new Error('Invalid expense amount.');
  }
  const amount = round2(data.amount);
  if (!description || amount <= 0) {
    throw new Error('Expense description and a positive amount are required.');
  }

  if (data.id) {
    const path = `expenses/${data.id}`;
    try {
      await updateDoc(doc(db, 'expenses', data.id), {
        date,
        category: data.category,
        description,
        amount,
        paymentMode: data.paymentMode,
        updatedAt: serverTimestamp(),
      });
      return data.id;
    } catch (error) {
      handleFirestoreError(error, OperationType.UPDATE, path);
    }
  } else {
    const ref = doc(collection(db, 'expenses'));
    const path = `expenses/${ref.id}`;
    try {
      await setDoc(ref, {
        ownerId: uid,
        date,
        category: data.category,
        description,
        amount,
        paymentMode: data.paymentMode,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      return ref.id;
    } catch (error) {
      handleFirestoreError(error, OperationType.CREATE, path);
    }
  }
}

export async function deleteExpense(expenseId: string): Promise<void> {
  const path = `expenses/${expenseId}`;
  try {
    await deleteDoc(doc(db, 'expenses', expenseId));
  } catch (error) {
    handleFirestoreError(error, OperationType.DELETE, path);
  }
}

// --- Safe Firestore Backup & Test Record Review ---

function serializeFirestoreValue(val: unknown): unknown {
  if (val instanceof Timestamp) {
    return val.toDate().toISOString();
  }
  if (Array.isArray(val)) {
    return val.map(serializeFirestoreValue);
  }
  if (val && typeof val === 'object') {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(val as Record<string, unknown>)) {
      out[k] = serializeFirestoreValue(v);
    }
    return out;
  }
  return val;
}

export interface WorkspaceBackupPayload {
  exportedAt: string;
  ownerId: string;
  collections: {
    settings: Record<string, unknown> | null;
    customers: Array<Record<string, unknown>>;
    invoices: Array<Record<string, unknown>>;
    payments: Array<Record<string, unknown>>;
    jobCostings: Array<Record<string, unknown>>;
    expenses: Array<Record<string, unknown>>;
  };
}

export async function exportWorkspaceBackup(uid: string): Promise<WorkspaceBackupPayload> {
  if (!uid || !BLUEPRINT_LIMITS.idPattern.test(uid)) {
    throw new Error('Invalid authenticated user ID.');
  }

  try {
    const [settingsSnap, custSnap, invSnap, paySnap, jobSnap, expSnap] = await Promise.all([
      getDoc(doc(db, 'settings', uid)),
      getDocs(query(collection(db, 'customers'), where('ownerId', '==', uid))),
      getDocs(query(collection(db, 'invoices'), where('ownerId', '==', uid))),
      getDocs(query(collection(db, 'payments'), where('ownerId', '==', uid))),
      getDocs(query(collection(db, 'jobCostings'), where('ownerId', '==', uid))),
      getDocs(query(collection(db, 'expenses'), where('ownerId', '==', uid))),
    ]);

    const invoicesWithItems = await Promise.all(
      invSnap.docs.map(async (invDoc) => {
        const itemsSnap = await getDocs(
          query(collection(db, 'invoices', invDoc.id, 'items'), where('ownerId', '==', uid))
        );
        const subItems = itemsSnap.docs.map((itemDoc) => ({
          id: itemDoc.id,
          ...(serializeFirestoreValue(itemDoc.data()) as Record<string, unknown>),
        }));
        return {
          id: invDoc.id,
          ...(serializeFirestoreValue(invDoc.data()) as Record<string, unknown>),
          subcollectionItems: subItems,
        };
      })
    );

    return {
      exportedAt: new Date().toISOString(),
      ownerId: uid,
      collections: {
        settings: settingsSnap.exists()
          ? (serializeFirestoreValue(settingsSnap.data()) as Record<string, unknown>)
          : null,
        customers: custSnap.docs.map((d) => ({
          id: d.id,
          ...(serializeFirestoreValue(d.data()) as Record<string, unknown>),
        })),
        invoices: invoicesWithItems,
        payments: paySnap.docs.map((d) => ({
          id: d.id,
          ...(serializeFirestoreValue(d.data()) as Record<string, unknown>),
        })),
        jobCostings: jobSnap.docs.map((d) => ({
          id: d.id,
          ...(serializeFirestoreValue(d.data()) as Record<string, unknown>),
        })),
        expenses: expSnap.docs.map((d) => ({
          id: d.id,
          ...(serializeFirestoreValue(d.data()) as Record<string, unknown>),
        })),
      },
    };
  } catch (error) {
    handleFirestoreError(error, OperationType.LIST, `backup/${uid}`);
  }
}

export interface FlaggedTestCandidate {
  collection: 'customers' | 'invoices' | 'jobCostings' | 'expenses';
  id: string;
  label: string;
  reason: string;
  dependentWarning: string;
  canDeleteSafely: boolean;
}

const TEST_TEXT_PATTERN =
  /\b(test(?:ing)?|dummy|sample|demo|placeholder|fake|asdf|qwerty|abc\s*xyz)\b/i;
const TEST_PHONE_PATTERN = /^(0{6,}|1{6,}|9{10}|12345\d*|9876543210)$/;

export function findFlaggedTestCandidates(input: {
  customers: Customer[];
  invoices: Invoice[];
  payments: Payment[];
  jobCostings: JobCosting[];
  expenses: Expense[];
}): FlaggedTestCandidate[] {
  const candidates: FlaggedTestCandidate[] = [];

  for (const c of input.customers) {
    const reasons: string[] = [];
    if (TEST_TEXT_PATTERN.test(c.name) || TEST_TEXT_PATTERN.test(c.address)) {
      reasons.push('Contains test/dummy/sample wording');
    }
    const digits = c.phone.replace(/\D/g, '');
    if (TEST_PHONE_PATTERN.test(digits)) {
      reasons.push(`Placeholder phone (${c.phone})`);
    }
    if (c.pincode === '000000' || c.pincode === '123456') {
      reasons.push(`Placeholder pincode (${c.pincode})`);
    }
    if (reasons.length > 0) {
      const linkedInvoices = input.invoices.filter((i) => i.customerId === c.id).length;
      const linkedJobs = input.jobCostings.filter((j) => j.customerId === c.id).length;
      const hasDeps = linkedInvoices > 0 || linkedJobs > 0;
      candidates.push({
        collection: 'customers',
        id: c.id,
        label: `${c.name} (${c.phone})`,
        reason: reasons.join(' · '),
        dependentWarning: hasDeps
          ? `Linked to ${linkedInvoices} invoice(s) and ${linkedJobs} job(s) — delete linked invoices first or keep for review.`
          : 'No linked invoices or jobs.',
        canDeleteSafely: !hasDeps,
      });
    }
  }

  for (const inv of input.invoices) {
    const reasons: string[] = [];
    if (
      TEST_TEXT_PATTERN.test(inv.customerName) ||
      TEST_TEXT_PATTERN.test(inv.notes || '') ||
      TEST_TEXT_PATTERN.test(inv.invoiceNumber)
    ) {
      reasons.push('Contains test/dummy/sample wording');
    }
    const digits = inv.customerPhone.replace(/\D/g, '');
    if (TEST_PHONE_PATTERN.test(digits)) {
      reasons.push(`Placeholder phone (${inv.customerPhone})`);
    }
    if (reasons.length > 0) {
      const linkedPayments = input.payments.filter((p) => p.invoiceId === inv.id).length;
      candidates.push({
        collection: 'invoices',
        id: inv.id,
        label: `${inv.invoiceNumber} — ${inv.customerName} (${inv.date})`,
        reason: reasons.join(' · '),
        dependentWarning:
          linkedPayments > 0
            ? `Includes ${linkedPayments} linked payment receipt(s) that will also be removed if deleted.`
            : 'No linked payments.',
        canDeleteSafely: true,
      });
    }
  }

  for (const job of input.jobCostings) {
    if (TEST_TEXT_PATTERN.test(job.jobTitle) || TEST_TEXT_PATTERN.test(job.notes || '')) {
      candidates.push({
        collection: 'jobCostings',
        id: job.id,
        label: `${job.jobTitle} (${job.date})`,
        reason: 'Contains test/dummy/sample wording',
        dependentWarning: 'Standalone job costing record.',
        canDeleteSafely: true,
      });
    }
  }

  for (const exp of input.expenses) {
    if (TEST_TEXT_PATTERN.test(exp.description)) {
      candidates.push({
        collection: 'expenses',
        id: exp.id,
        label: `${exp.category}: ${exp.description} (${exp.date})`,
        reason: 'Contains test/dummy/sample wording',
        dependentWarning: 'Standalone expense record.',
        canDeleteSafely: true,
      });
    }
  }

  return candidates;
}
