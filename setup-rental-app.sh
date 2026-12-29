#!/usr/bin/env bash
set -euo pipefail

APP_DIR="${1:-rental-quotation-app}"
mkdir -p "$APP_DIR"
cd "$APP_DIR"

mkdir -p .github/workflows
mkdir -p app
mkdir -p 'app/(tabs)'
mkdir -p app/bill
mkdir -p app/bill/edit
mkdir -p app/bill/preview
mkdir -p app/item
mkdir -p components
mkdir -p store
mkdir -p types
mkdir -p utils

cat <<'EXPO_FILE_EOF' > .github/workflows/build-android-apk.yml
name: Build Android APK

on:
  push:
    branches: [main]
  workflow_dispatch:

jobs:
  android-apk:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repo
        uses: actions/checkout@v4

      - name: Setup Node
        uses: actions/setup-node@v4
        with:
          node-version: 22

      - name: Setup Expo & EAS CLI
        uses: expo/expo-github-action@v9
        with:
          eas-version: latest
          token: ${{ secrets.EXPO_TOKEN }}

      - name: Install dependencies
        run: |
          npm install
          npx expo install --fix

      - name: Build Android APK via EAS
        run: npx eas-cli build --platform android --profile preview --non-interactive --no-wait
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > .gitignore
node_modules/
.expo/
dist/
web-build/
expo-env.d.ts
*.orig.*
*.jks
*.p8
*.p12
*.key
*.mobileprovision
*.log
.DS_Store
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > README.md
# Rental Quotes — Expo App (Android & Web)

An offline-first **Expo (SDK 58)** app for functional item rental businesses. Built with **Expo Router**, **Zustand (`persist`)**, and **AsyncStorage** (zero SQL databases required), plus **JSON Export/Import backups**, **WhatsApp quotation summaries**, and **PDF quotation export**.

## Features

- **Items Library:** Add, edit, search, filter by category, and archive rental items (`per day`, `per event`, or `flat` fee).
- **Bill Builder:** Pick catalog items or add custom charges, edit quantities/days/rates per bill, enter customer & event details, and calculate subtotal, discount (`flat` or `%`), delivery fee, refundable security deposit, advance paid, and balance due.
- **Bills Library:** Filter by status (`Quotation`, `Confirmed`, `Returned`, `Cancelled`), search by quote number / customer / phone, edit saved bills, duplicate quotes, and delete bills.
- **Price Snapshots:** Saved bills copy item name and rate at billing time, so editing catalog prices later never alters old customer quotations.
- **Quotation PDF & Preview:** Preview a formatted A4 quotation right inside the app, export/share as PDF on Android (via `expo-print` + `expo-sharing`), or print / Save as PDF on Web.
- **WhatsApp Summary:** One-tap formatted summary sent to the customer's phone via WhatsApp.
- **Store Settings:** Update company name, tagline, address, phone, email, registration number, currency, quote prefix, decimal places, terms & conditions, footer note, and offline Base64 logo.
- **JSON Backup & Restore:** Export the entire store (`items`, `bills`, `settings`) to a `.json` file and restore it on Android or Web.

## Quick Start (GitHub Codespaces or Local Terminal)

```bash
npm install
npx expo install --fix
npx expo start --web
```

> Tip: In Codespaces, click **Open in Browser** when port `8081` becomes ready.

## Build an Installable Android APK (Cloud Build — No Android Studio Needed)

1. Create a free account at [expo.dev](https://expo.dev).
2. Run:
   ```bash
   npm install -g eas-cli
   eas login
   eas build -p android --profile preview
   ```
3. Accept keystore generation when prompted (`Y`).
4. When the build finishes (~5–10 minutes), scan the QR code or open the download URL on your Android phone to install the `.apk`.

## Automated APK Builds via GitHub Actions

This repo includes `.github/workflows/build-android-apk.yml`.
1. Generate an Expo access token on `expo.dev`.
2. Add it to your GitHub repo under **Settings → Secrets and variables → Actions → New repository secret** as `EXPO_TOKEN`.
3. Update `android.package` in `app.json` (e.g., `com.yourbusiness.rentalquotes`) and run one interactive `eas build` once if credentials haven't been initialized yet.

## Build Static Web Bundle

```bash
npx expo export --platform web
```

Outputs a Single Page Application (SPA) to `dist/` ready for Netlify, Vercel, or any static host (with SPA fallback rewrite to `index.html`).

## Adding an App Icon Later

Place a 1024×1024 PNG at `assets/icon.png` and add `"icon": "./assets/icon.png"` inside `"expo"` in `app.json`, plus `"foregroundImage": "./assets/icon.png"` inside `"android.adaptiveIcon"`.
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > app.json
{
  "expo": {
    "name": "Rental Quotes",
    "slug": "rental-quotes",
    "version": "1.0.0",
    "orientation": "portrait",
    "scheme": "rentalquotes",
    "userInterfaceStyle": "light",
    "android": {
      "package": "com.yourcompany.rentalquotes",
      "adaptiveIcon": {
        "backgroundColor": "#1d4ed8"
      }
    },
    "web": {
      "bundler": "metro",
      "output": "single"
    },
    "plugins": [
      "expo-router"
    ]
  }
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/(tabs)/_layout.tsx'
import React from 'react';
import { Tabs } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';

export default function TabsLayout() {
  return (
    <Tabs screenOptions={{ tabBarActiveTintColor: '#1d4ed8' }}>
      <Tabs.Screen
        name="index"
        options={{
          title: 'Bills',
          tabBarIcon: ({ color, size }) => <Ionicons name="receipt-outline" color={color} size={size} />,
        }}
      />
      <Tabs.Screen
        name="new-bill"
        options={{
          title: 'New Bill',
          tabBarIcon: ({ color, size }) => <Ionicons name="add-circle-outline" color={color} size={size} />,
        }}
      />
      <Tabs.Screen
        name="items"
        options={{
          title: 'Items',
          tabBarIcon: ({ color, size }) => <Ionicons name="cube-outline" color={color} size={size} />,
        }}
      />
      <Tabs.Screen
        name="settings"
        options={{
          title: 'Settings',
          tabBarIcon: ({ color, size }) => <Ionicons name="settings-outline" color={color} size={size} />,
        }}
      />
    </Tabs>
  );
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/(tabs)/index.tsx'
import React, { useMemo, useState } from 'react';
import { FlatList, Pressable, StyleSheet, Text, TextInput, View } from 'react-native';
import { useRouter } from 'expo-router';
import { BillStatus } from '@/types/models';
import { useRentalStore } from '@/store/useRentalStore';
import { calcBillTotalForList, formatMoney } from '@/utils/money';
import { StatusBadge } from '@/components/StatusBadge';

const FILTERS: Array<'all' | BillStatus> = ['all', 'quotation', 'confirmed', 'returned', 'cancelled'];

export default function BillsLibraryScreen() {
  const router = useRouter();
  const bills = useRentalStore((s) => s.bills);
  const settings = useRentalStore((s) => s.settings);
  const [query, setQuery] = useState('');
  const [filter, setFilter] = useState<'all' | BillStatus>('all');

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return bills.filter((b) => {
      if (filter !== 'all' && b.status !== filter) return false;
      if (!q) return true;
      return (
        b.quoteNumber.toLowerCase().includes(q) ||
        b.customer.name.toLowerCase().includes(q) ||
        b.customer.phone.toLowerCase().includes(q)
      );
    });
  }, [bills, query, filter]);

  return (
    <View style={styles.container}>
      <View style={styles.inner}>
        <TextInput
          style={styles.search}
          placeholder="Search quote #, customer, or phone..."
          value={query}
          onChangeText={setQuery}
        />
        <View style={styles.chips}>
          {FILTERS.map((f) => (
            <Pressable
              key={f}
              onPress={() => setFilter(f)}
              style={[styles.chip, filter === f && styles.chipActive]}
            >
              <Text style={[styles.chipText, filter === f && styles.chipTextActive]}>
                {f === 'all' ? `All (${bills.length})` : f.charAt(0).toUpperCase() + f.slice(1)}
              </Text>
            </Pressable>
          ))}
        </View>

        <FlatList
          data={filtered}
          keyExtractor={(b) => b.id}
          contentContainerStyle={styles.list}
          ListEmptyComponent={
            <View style={styles.emptyWrap}>
              <Text style={styles.empty}>No bills found. Create your first customer quotation.</Text>
              <Pressable style={styles.ctaBtn} onPress={() => router.push('/new-bill')}>
                <Text style={styles.ctaText}>+ Create New Bill</Text>
              </Pressable>
            </View>
          }
          renderItem={({ item }) => {
            const totals = calcBillTotalForList(item);
            return (
              <Pressable style={styles.card} onPress={() => router.push(`/bill/${item.id}`)}>
                <View style={styles.topRow}>
                  <Text style={styles.quoteNo}>{item.quoteNumber}</Text>
                  <StatusBadge status={item.status} />
                </View>
                <Text style={styles.customer}>{item.customer.name}</Text>
                <Text style={styles.meta}>
                  Event: {item.eventDate || 'TBD'} • {item.lineItems.length} item{item.lineItems.length === 1 ? '' : 's'}
                </Text>
                <View style={[styles.topRow, { marginTop: 8 }]}>
                  <Text style={styles.meta}>
                    Total: {formatMoney(totals.rentalTotal, settings.currency, settings.decimals)}
                  </Text>
                  <Text style={styles.total}>
                    Balance: {formatMoney(totals.balanceDue, settings.currency, settings.decimals)}
                  </Text>
                </View>
              </Pressable>
            );
          }}
        />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#f3f4f6', alignItems: 'center' },
  inner: { flex: 1, width: '100%', maxWidth: 840 },
  search: { margin: 14, marginBottom: 8, backgroundColor: '#fff', borderRadius: 10, padding: 10, borderWidth: 1, borderColor: '#d1d5db' },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 6, paddingHorizontal: 14, marginBottom: 8 },
  chip: { paddingHorizontal: 10, paddingVertical: 6, borderRadius: 999, backgroundColor: '#e5e7eb' },
  chipActive: { backgroundColor: '#1d4ed8' },
  chipText: { fontSize: 12, fontWeight: '600', color: '#374151' },
  chipTextActive: { color: '#fff' },
  list: { padding: 14, gap: 10, paddingBottom: 30 },
  card: { backgroundColor: '#fff', borderRadius: 12, padding: 14, borderWidth: 1, borderColor: '#e5e7eb' },
  topRow: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' },
  quoteNo: { fontSize: 13, fontWeight: '700', color: '#6b7280' },
  customer: { fontSize: 16, fontWeight: '700', color: '#111827', marginTop: 4 },
  meta: { fontSize: 12, color: '#6b7280', marginTop: 2 },
  total: { fontSize: 14, fontWeight: '700', color: '#1d4ed8' },
  emptyWrap: { alignItems: 'center', marginTop: 40, gap: 12 },
  empty: { textAlign: 'center', color: '#6b7280', paddingHorizontal: 24 },
  ctaBtn: { backgroundColor: '#1d4ed8', paddingHorizontal: 18, paddingVertical: 11, borderRadius: 10 },
  ctaText: { color: '#fff', fontWeight: '700' },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/(tabs)/items.tsx'
import React, { useMemo, useState } from 'react';
import { FlatList, Pressable, ScrollView, StyleSheet, Text, TextInput, View } from 'react-native';
import { useRouter } from 'expo-router';
import { useRentalStore } from '@/store/useRentalStore';
import { formatMoney } from '@/utils/money';

export default function ItemsScreen() {
  const router = useRouter();
  const items = useRentalStore((s) => s.items);
  const settings = useRentalStore((s) => s.settings);
  const [query, setQuery] = useState('');
  const [selectedCategory, setSelectedCategory] = useState('All');

  const categories = useMemo(() => {
    const unique = Array.from(new Set(items.map((i) => i.category).filter(Boolean))).sort();
    return ['All', ...unique];
  }, [items]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return items.filter((i) => {
      if (selectedCategory !== 'All' && i.category !== selectedCategory) return false;
      return !q || i.name.toLowerCase().includes(q) || i.category.toLowerCase().includes(q);
    });
  }, [items, query, selectedCategory]);

  return (
    <View style={styles.container}>
      <View style={styles.inner}>
        <View style={styles.topBar}>
          <TextInput style={styles.search} placeholder="Search items..." value={query} onChangeText={setQuery} />
          <Pressable style={styles.addBtn} onPress={() => router.push('/item/new')}>
            <Text style={styles.addText}>+ Add</Text>
          </Pressable>
        </View>

        {categories.length > 1 && (
          <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chips}>
            {categories.map((cat) => (
              <Pressable
                key={cat}
                onPress={() => setSelectedCategory(cat)}
                style={[styles.chip, selectedCategory === cat && styles.chipActive]}
              >
                <Text style={[styles.chipText, selectedCategory === cat && styles.chipTextActive]}>{cat}</Text>
              </Pressable>
            ))}
          </ScrollView>
        )}

        <FlatList
          data={filtered}
          keyExtractor={(i) => i.id}
          contentContainerStyle={styles.list}
          ListEmptyComponent={
            <Text style={styles.empty}>
              No items yet. Tap "+ Add" to build your rental catalog, or load sample items in Settings.
            </Text>
          }
          renderItem={({ item }) => (
            <Pressable
              style={[styles.card, item.isArchived && { opacity: 0.55 }]}
              onPress={() => router.push(`/item/${item.id}`)}
            >
              <View style={{ flex: 1 }}>
                <Text style={styles.name}>{item.name}{item.isArchived ? ' (Archived)' : ''}</Text>
                <Text style={styles.meta}>
                  {item.category} • per {item.pricingUnit}
                  {item.stockQty ? ` • Stock: ${item.stockQty}` : ''}
                </Text>
                {item.details ? <Text style={styles.details}>{item.details}</Text> : null}
              </View>
              <Text style={styles.price}>{formatMoney(item.unitPrice, settings.currency, settings.decimals)}</Text>
            </Pressable>
          )}
        />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#f3f4f6', alignItems: 'center' },
  inner: { flex: 1, width: '100%', maxWidth: 840 },
  topBar: { flexDirection: 'row', gap: 8, padding: 14, paddingBottom: 8, alignItems: 'center' },
  search: { flex: 1, backgroundColor: '#fff', borderRadius: 10, paddingHorizontal: 12, paddingVertical: 10, borderWidth: 1, borderColor: '#d1d5db' },
  addBtn: { backgroundColor: '#1d4ed8', paddingHorizontal: 16, paddingVertical: 11, borderRadius: 10 },
  addText: { color: '#fff', fontWeight: '700' },
  chips: { paddingHorizontal: 14, paddingBottom: 10, gap: 6, alignItems: 'center' },
  chip: { paddingHorizontal: 12, paddingVertical: 6, borderRadius: 999, backgroundColor: '#e5e7eb' },
  chipActive: { backgroundColor: '#1d4ed8' },
  chipText: { fontSize: 12, fontWeight: '600', color: '#374151' },
  chipTextActive: { color: '#fff' },
  list: { paddingHorizontal: 14, paddingBottom: 24, gap: 10 },
  card: { flexDirection: 'row', alignItems: 'center', backgroundColor: '#fff', borderRadius: 12, padding: 14, borderWidth: 1, borderColor: '#e5e7eb' },
  name: { fontSize: 15, fontWeight: '700', color: '#111827' },
  meta: { fontSize: 12, color: '#6b7280', marginTop: 2 },
  details: { fontSize: 12, color: '#4b5563', marginTop: 4 },
  price: { fontSize: 14, fontWeight: '700', color: '#1d4ed8', marginLeft: 10 },
  empty: { textAlign: 'center', color: '#6b7280', marginTop: 40, paddingHorizontal: 24 },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/(tabs)/new-bill.tsx'
import React, { useState } from 'react';
import { BillForm } from '@/components/BillForm';

export default function NewBillScreen() {
  const [formKey, setFormKey] = useState(0);
  return <BillForm key={formKey} onSaved={() => setFormKey((k) => k + 1)} />;
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/(tabs)/settings.tsx'
import React, { useEffect, useState } from 'react';
import { Image, Pressable, ScrollView, StyleSheet, Text, TextInput, View } from 'react-native';
import * as ImagePicker from 'expo-image-picker';
import { useRentalStore } from '@/store/useRentalStore';
import { exportBackupJson, importBackupJson } from '@/utils/backup';
import { confirmAction, notify } from '@/utils/notify';

export default function SettingsScreen() {
  const settings = useRentalStore((s) => s.settings);
  const updateSettings = useRentalStore((s) => s.updateSettings);
  const loadSampleItems = useRentalStore((s) => s.loadSampleItems);
  const buildBackupPayload = useRentalStore((s) => s.buildBackupPayload);
  const restoreBackupPayload = useRentalStore((s) => s.restoreBackupPayload);

  const [companyName, setCompanyName] = useState(settings.companyName);
  const [tagline, setTagline] = useState(settings.tagline);
  const [address, setAddress] = useState(settings.address);
  const [phone, setPhone] = useState(settings.phone);
  const [email, setEmail] = useState(settings.email);
  const [regNumber, setRegNumber] = useState(settings.regNumber);
  const [currency, setCurrency] = useState(settings.currency);
  const [decimals, setDecimals] = useState<0 | 2>(settings.decimals);
  const [quotePrefix, setQuotePrefix] = useState(settings.quotePrefix);
  const [nextQuoteSeq, setNextQuoteSeq] = useState(String(settings.nextQuoteSeq));
  const [terms, setTerms] = useState(settings.quotationTerms);
  const [footerNote, setFooterNote] = useState(settings.footerNote);

  useEffect(() => {
    setCompanyName(settings.companyName);
    setTagline(settings.tagline);
    setAddress(settings.address);
    setPhone(settings.phone);
    setEmail(settings.email);
    setRegNumber(settings.regNumber);
    setCurrency(settings.currency);
    setDecimals(settings.decimals);
    setQuotePrefix(settings.quotePrefix);
    setNextQuoteSeq(String(settings.nextQuoteSeq));
    setTerms(settings.quotationTerms);
    setFooterNote(settings.footerNote);
  }, [settings]);

  const save = () => {
    const parsedSeq = parseInt(nextQuoteSeq, 10);
    updateSettings({
      companyName: companyName.trim(),
      tagline: tagline.trim(),
      address: address.trim(),
      phone: phone.trim(),
      email: email.trim(),
      regNumber: regNumber.trim(),
      currency: currency.trim() || 'LKR',
      decimals,
      quotePrefix: quotePrefix.trim() || 'QT',
      nextQuoteSeq: Number.isFinite(parsedSeq) && parsedSeq >= 1 ? parsedSeq : settings.nextQuoteSeq,
      quotationTerms: terms.trim(),
      footerNote: footerNote.trim(),
    });
    notify('Saved', 'Store settings updated for future quotations.');
  };

  const pickLogo = async () => {
    const result = await ImagePicker.launchImageLibraryAsync({
      mediaTypes: ['images'],
      allowsEditing: true,
      quality: 0.4,
      base64: true,
    });
    if (!result.canceled && result.assets[0]?.base64) {
      const mime = result.assets[0].mimeType || 'image/png';
      updateSettings({ logoBase64: `data:${mime};base64,${result.assets[0].base64}` });
    }
  };

  const handleExport = async () => {
    try {
      await exportBackupJson(buildBackupPayload());
    } catch (err) {
      notify('Export failed', String(err));
    }
  };

  const handleImport = async () => {
    try {
      const payload = await importBackupJson();
      if (!payload) return;
      confirmAction(
        'Restore Backup',
        `Replace current data with ${payload.items.length} items and ${payload.bills.length} bills?`,
        'Restore',
        () => {
          restoreBackupPayload(payload);
          notify('Restored', `Loaded ${payload.items.length} items and ${payload.bills.length} bills.`);
        }
      );
    } catch (err) {
      notify('Import failed', String(err));
    }
  };

  const handleSeedSamples = () => {
    const added = loadSampleItems();
    notify(
      'Sample Items',
      added > 0
        ? `Added ${added} sample rental items to your library.`
        : 'All sample items are already in your library.'
    );
  };

  return (
    <ScrollView style={styles.container} contentContainerStyle={styles.content}>
      <View style={styles.inner}>
        <View style={styles.card}>
          <Text style={styles.title}>Company Logo</Text>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
            {settings.logoBase64 ? (
              <Image source={{ uri: settings.logoBase64 }} style={styles.logo} />
            ) : (
              <View style={[styles.logo, styles.logoPlaceholder]}>
                <Text style={{ color: '#6b7280', fontSize: 11 }}>No Logo</Text>
              </View>
            )}
            <Pressable style={styles.btnSmall} onPress={pickLogo}>
              <Text style={styles.btnText}>Choose Logo</Text>
            </Pressable>
            {settings.logoBase64 && (
              <Pressable style={styles.btnOutlineSmall} onPress={() => updateSettings({ logoBase64: null })}>
                <Text style={{ color: '#b91c1c', fontWeight: '700' }}>Remove</Text>
              </Pressable>
            )}
          </View>
        </View>

        <View style={styles.card}>
          <Text style={styles.title}>Company Details (Shown on Quotations)</Text>
          <Text style={styles.label}>Company Name</Text>
          <TextInput style={styles.input} value={companyName} onChangeText={setCompanyName} />
          <Text style={styles.label}>Tagline</Text>
          <TextInput style={styles.input} value={tagline} onChangeText={setTagline} />
          <Text style={styles.label}>Address</Text>
          <TextInput style={[styles.input, { minHeight: 56 }]} multiline value={address} onChangeText={setAddress} />
          <Text style={styles.label}>Phone / WhatsApp</Text>
          <TextInput style={styles.input} value={phone} onChangeText={setPhone} />
          <Text style={styles.label}>Email</Text>
          <TextInput style={styles.input} value={email} onChangeText={setEmail} />
          <Text style={styles.label}>Business Reg / Tax No. (optional)</Text>
          <TextInput style={styles.input} value={regNumber} onChangeText={setRegNumber} />
        </View>

        <View style={styles.card}>
          <Text style={styles.title}>Quotation Defaults</Text>
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Currency</Text>
              <TextInput style={styles.input} value={currency} onChangeText={setCurrency} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Quote Prefix</Text>
              <TextInput style={styles.input} value={quotePrefix} onChangeText={setQuotePrefix} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Next #</Text>
              <TextInput style={styles.input} keyboardType="number-pad" value={nextQuoteSeq} onChangeText={setNextQuoteSeq} />
            </View>
          </View>
          <Text style={styles.label}>Decimal Places</Text>
          <View style={{ flexDirection: 'row', gap: 8, marginBottom: 12 }}>
            {([0, 2] as const).map((d) => (
              <Pressable
                key={d}
                style={[styles.chip, decimals === d && styles.chipActive]}
                onPress={() => setDecimals(d)}
              >
                <Text style={[styles.chipText, decimals === d && { color: '#fff' }]}>
                  {d === 0 ? 'Whole Numbers (250)' : 'Two Decimals (250.00)'}
                </Text>
              </Pressable>
            ))}
          </View>
          <Text style={styles.label}>Terms & Conditions</Text>
          <TextInput style={[styles.input, { minHeight: 90 }]} multiline value={terms} onChangeText={setTerms} />
          <Text style={styles.label}>Footer Note</Text>
          <TextInput style={styles.input} value={footerNote} onChangeText={setFooterNote} />
          <Pressable style={styles.btn} onPress={save}>
            <Text style={styles.btnText}>Save Settings</Text>
          </Pressable>
        </View>

        <View style={styles.card}>
          <Text style={styles.title}>Data Backup (.json) & Sample Data</Text>
          <View style={{ flexDirection: 'row', gap: 10, marginBottom: 10 }}>
            <Pressable style={[styles.btn, { flex: 1 }]} onPress={handleExport}>
              <Text style={styles.btnText}>Export Backup</Text>
            </Pressable>
            <Pressable style={[styles.btn, styles.btnOutline, { flex: 1 }]} onPress={handleImport}>
              <Text style={styles.btnOutlineText}>Import Backup</Text>
            </Pressable>
          </View>
          <Pressable style={[styles.btn, styles.btnNeutral]} onPress={handleSeedSamples}>
            <Text style={{ color: '#111827', fontWeight: '700' }}>Load Sample Rental Items</Text>
          </Pressable>
        </View>
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#f3f4f6' },
  content: { padding: 14, paddingBottom: 40, alignItems: 'center' },
  inner: { width: '100%', maxWidth: 840, gap: 12 },
  card: { backgroundColor: '#fff', borderRadius: 12, padding: 14, borderWidth: 1, borderColor: '#e5e7eb' },
  title: { fontSize: 16, fontWeight: '700', color: '#111827', marginBottom: 10 },
  label: { fontSize: 12, fontWeight: '600', color: '#374151', marginBottom: 4 },
  input: { backgroundColor: '#f9fafb', borderWidth: 1, borderColor: '#d1d5db', borderRadius: 8, paddingHorizontal: 10, paddingVertical: 8, marginBottom: 10 },
  logo: { width: 64, height: 64, borderRadius: 10, borderWidth: 1, borderColor: '#e5e7eb' },
  logoPlaceholder: { alignItems: 'center', justifyContent: 'center', backgroundColor: '#f3f4f6' },
  chip: { paddingHorizontal: 12, paddingVertical: 7, borderRadius: 999, backgroundColor: '#e5e7eb' },
  chipActive: { backgroundColor: '#1d4ed8' },
  chipText: { fontSize: 12, fontWeight: '600', color: '#374151' },
  btn: { backgroundColor: '#1d4ed8', paddingVertical: 13, borderRadius: 10, alignItems: 'center' },
  btnSmall: { backgroundColor: '#1d4ed8', paddingHorizontal: 14, paddingVertical: 10, borderRadius: 8 },
  btnOutlineSmall: { borderWidth: 1, borderColor: '#b91c1c', paddingHorizontal: 12, paddingVertical: 10, borderRadius: 8 },
  btnText: { color: '#fff', fontWeight: '700' },
  btnOutline: { backgroundColor: '#fff', borderWidth: 1, borderColor: '#1d4ed8' },
  btnOutlineText: { color: '#1d4ed8', fontWeight: '700' },
  btnNeutral: { backgroundColor: '#e5e7eb' },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > app/_layout.tsx
import React, { useEffect } from 'react';
import { ActivityIndicator, View } from 'react-native';
import { Stack } from 'expo-router';
import { StatusBar } from 'expo-status-bar';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { useRentalStore } from '@/store/useRentalStore';

export default function RootLayout() {
  const hydrated = useRentalStore((s) => s._hasHydrated);

  useEffect(() => {
    if (useRentalStore.persist.hasHydrated()) {
      useRentalStore.getState().setHasHydrated(true);
    }
  }, []);

  if (!hydrated) {
    return (
      <SafeAreaProvider>
        <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', backgroundColor: '#f3f4f6' }}>
          <ActivityIndicator size="large" color="#1d4ed8" />
        </View>
      </SafeAreaProvider>
    );
  }

  return (
    <SafeAreaProvider>
      <StatusBar style="dark" />
      <Stack screenOptions={{ headerBackTitle: 'Back' }}>
        <Stack.Screen name="(tabs)" options={{ headerShown: false }} />
        <Stack.Screen name="item/[id]" options={{ title: 'Item Details' }} />
        <Stack.Screen name="bill/[id]" options={{ title: 'Bill Details' }} />
        <Stack.Screen name="bill/edit/[id]" options={{ title: 'Edit Bill' }} />
        <Stack.Screen name="bill/preview/[id]" options={{ title: 'Quotation Preview' }} />
      </Stack>
    </SafeAreaProvider>
  );
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/bill/[id].tsx'
import React from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useLocalSearchParams, useRouter } from 'expo-router';
import { BillStatus } from '@/types/models';
import { useRentalStore } from '@/store/useRentalStore';
import { calcBillTotalForList, calcLineTotal, formatMoney } from '@/utils/money';
import { shareWhatsAppSummary } from '@/utils/quotationExport';
import { confirmAction, notify } from '@/utils/notify';
import { StatusBadge } from '@/components/StatusBadge';

const STATUSES: BillStatus[] = ['quotation', 'confirmed', 'returned', 'cancelled'];

export default function BillDetailScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const router = useRouter();
  const bill = useRentalStore((s) => s.bills.find((b) => b.id === id));
  const settings = useRentalStore((s) => s.settings);
  const setBillStatus = useRentalStore((s) => s.setBillStatus);
  const duplicateBill = useRentalStore((s) => s.duplicateBill);
  const deleteBill = useRentalStore((s) => s.deleteBill);

  if (!bill) {
    return (
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
        <Text>Bill not found.</Text>
      </View>
    );
  }

  const fmt = (n: number) => formatMoney(n, settings.currency, settings.decimals);
  const totals = calcBillTotalForList(bill);

  const handleWhatsApp = async () => {
    try {
      await shareWhatsAppSummary(bill, settings);
    } catch (err) {
      notify('Could not open WhatsApp', String(err));
    }
  };

  return (
    <ScrollView style={styles.container} contentContainerStyle={styles.content}>
      <View style={styles.inner}>
        <View style={styles.card}>
          <View style={styles.row}>
            <Text style={styles.quoteNo}>{bill.quoteNumber}</Text>
            <StatusBadge status={bill.status} />
          </View>
          <Text style={styles.customer}>{bill.customer.name}</Text>
          {bill.customer.phone ? <Text style={styles.meta}>{bill.customer.phone}</Text> : null}
          {bill.customer.address ? <Text style={styles.meta}>{bill.customer.address}</Text> : null}
          <Text style={styles.meta}>
            Event: {bill.eventDate || 'TBD'} → Return: {bill.returnDate || 'TBD'} ({bill.rentalDays}d)
          </Text>
        </View>

        <View style={styles.card}>
          <Text style={styles.sectionTitle}>Items</Text>
          {bill.lineItems.map((l) => (
            <View key={l.id} style={styles.lineRow}>
              <Text style={{ flex: 1 }}>
                {l.pricingUnitSnapshot === 'flat' ? l.nameSnapshot : `${l.quantity}× ${l.nameSnapshot}`}
                {l.pricingUnitSnapshot === 'day' ? ` (${l.days}d)` : ''}
              </Text>
              <Text style={{ fontWeight: '600' }}>{fmt(calcLineTotal(l))}</Text>
            </View>
          ))}
          <View style={styles.divider} />
          {totals.discountAmount > 0 && (
            <View style={styles.lineRow}>
              <Text>Discount</Text>
              <Text>- {fmt(totals.discountAmount)}</Text>
            </View>
          )}
          {bill.deliveryFee > 0 && (
            <View style={styles.lineRow}>
              <Text>Delivery / Setup</Text>
              <Text>{fmt(bill.deliveryFee)}</Text>
            </View>
          )}
          <View style={styles.lineRow}>
            <Text style={{ fontWeight: '700' }}>Rental Total</Text>
            <Text style={{ fontWeight: '700' }}>{fmt(totals.rentalTotal)}</Text>
          </View>
          {bill.securityDeposit > 0 && (
            <View style={styles.lineRow}>
              <Text>Refundable Deposit</Text>
              <Text>{fmt(bill.securityDeposit)}</Text>
            </View>
          )}
          {bill.advancePaid > 0 && (
            <View style={styles.lineRow}>
              <Text>Advance Paid</Text>
              <Text>- {fmt(bill.advancePaid)}</Text>
            </View>
          )}
          <View style={styles.lineRow}>
            <Text style={{ fontWeight: '700', color: '#1d4ed8' }}>Balance Due</Text>
            <Text style={{ fontWeight: '700', color: '#1d4ed8' }}>{fmt(totals.balanceDue)}</Text>
          </View>
        </View>

        <View style={styles.card}>
          <Text style={styles.sectionTitle}>Update Status</Text>
          <View style={styles.chips}>
            {STATUSES.map((st) => (
              <Pressable
                key={st}
                style={[styles.chip, bill.status === st && styles.chipActive]}
                onPress={() => setBillStatus(bill.id, st)}
              >
                <Text style={[styles.chipText, bill.status === st && { color: '#fff' }]}>{st}</Text>
              </Pressable>
            ))}
          </View>
        </View>

        <Pressable style={styles.btn} onPress={() => router.push(`/bill/preview/${bill.id}`)}>
          <Text style={styles.btnText}>Preview & Send Quotation PDF</Text>
        </Pressable>
        <Pressable style={[styles.btn, { backgroundColor: '#15803d' }]} onPress={handleWhatsApp}>
          <Text style={styles.btnText}>Share Summary on WhatsApp</Text>
        </Pressable>
        <Pressable style={[styles.btn, styles.btnOutline]} onPress={() => router.push(`/bill/edit/${bill.id}`)}>
          <Text style={styles.btnOutlineText}>Edit Bill</Text>
        </Pressable>
        <Pressable
          style={[styles.btn, styles.btnOutline]}
          onPress={() => {
            const copy = duplicateBill(bill.id);
            if (copy) router.replace(`/bill/${copy.id}`);
          }}
        >
          <Text style={styles.btnOutlineText}>Duplicate Quote</Text>
        </Pressable>
        <Pressable
          style={[styles.btn, { backgroundColor: '#fee2e2' }]}
          onPress={() =>
            confirmAction(
              'Delete Bill',
              'Remove this bill permanently?',
              'Delete',
              () => {
                deleteBill(bill.id);
                router.replace('/');
              },
              true
            )
          }
        >
          <Text style={{ color: '#b91c1c', fontWeight: '700' }}>Delete Bill</Text>
        </Pressable>
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#f3f4f6' },
  content: { padding: 14, paddingBottom: 40, alignItems: 'center' },
  inner: { width: '100%', maxWidth: 840, gap: 10 },
  card: { backgroundColor: '#fff', borderRadius: 12, padding: 14, borderWidth: 1, borderColor: '#e5e7eb' },
  row: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' },
  quoteNo: { fontSize: 13, fontWeight: '700', color: '#6b7280' },
  customer: { fontSize: 20, fontWeight: '700', color: '#111827', marginTop: 4 },
  meta: { fontSize: 13, color: '#4b5563', marginTop: 2 },
  sectionTitle: { fontSize: 15, fontWeight: '700', marginBottom: 8 },
  lineRow: { flexDirection: 'row', justifyContent: 'space-between', paddingVertical: 4 },
  divider: { height: 1, backgroundColor: '#e5e7eb', marginVertical: 8 },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 6 },
  chip: { paddingHorizontal: 12, paddingVertical: 6, borderRadius: 999, backgroundColor: '#e5e7eb' },
  chipActive: { backgroundColor: '#1d4ed8' },
  chipText: { fontSize: 12, fontWeight: '600', textTransform: 'capitalize' },
  btn: { backgroundColor: '#1d4ed8', paddingVertical: 13, borderRadius: 10, alignItems: 'center' },
  btnText: { color: '#fff', fontWeight: '700' },
  btnOutline: { backgroundColor: '#fff', borderWidth: 1, borderColor: '#1d4ed8' },
  btnOutlineText: { color: '#1d4ed8', fontWeight: '700' },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/bill/edit/[id].tsx'
import React from 'react';
import { Text, View } from 'react-native';
import { useLocalSearchParams } from 'expo-router';
import { useRentalStore } from '@/store/useRentalStore';
import { BillForm } from '@/components/BillForm';

export default function EditBillScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const bill = useRentalStore((s) => s.bills.find((b) => b.id === id));

  if (!bill) {
    return (
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
        <Text>Bill not found.</Text>
      </View>
    );
  }

  return <BillForm existingBill={bill} />;
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/bill/preview/[id].tsx'
import React, { useMemo } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useLocalSearchParams } from 'expo-router';
import { useRentalStore } from '@/store/useRentalStore';
import { buildQuotationHtml } from '@/utils/quotationHtml';
import { exportQuotationPdf } from '@/utils/quotationExport';
import { notify } from '@/utils/notify';
import { QuotationPreview } from '@/components/QuotationPreview';

export default function PreviewBillScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const bill = useRentalStore((s) => s.bills.find((b) => b.id === id));
  const settings = useRentalStore((s) => s.settings);

  const html = useMemo(() => (bill ? buildQuotationHtml(bill, settings) : ''), [bill, settings]);

  if (!bill) {
    return (
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
        <Text>Bill not found.</Text>
      </View>
    );
  }

  const handleExport = async () => {
    try {
      await exportQuotationPdf(bill, settings);
    } catch (err) {
      notify('PDF Error', String(err));
    }
  };

  return (
    <View style={{ flex: 1 }}>
      <QuotationPreview html={html} />
      <View style={styles.footer}>
        <Pressable style={styles.btn} onPress={handleExport}>
          <Text style={styles.btnText}>Export / Share PDF</Text>
        </Pressable>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  footer: { padding: 12, backgroundColor: '#fff', borderTopWidth: 1, borderColor: '#e5e7eb', alignItems: 'center' },
  btn: { backgroundColor: '#1d4ed8', paddingVertical: 14, borderRadius: 10, alignItems: 'center', width: '100%', maxWidth: 420 },
  btnText: { color: '#fff', fontWeight: '700', fontSize: 15 },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > 'app/item/[id].tsx'
import React, { useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, TextInput, View } from 'react-native';
import { useLocalSearchParams, useRouter } from 'expo-router';
import { PricingUnit } from '@/types/models';
import { useRentalStore } from '@/store/useRentalStore';
import { confirmAction, notify } from '@/utils/notify';

const UNITS: PricingUnit[] = ['day', 'event', 'flat'];

export default function ItemDetailScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const router = useRouter();
  const isNew = id === 'new';

  const existing = useRentalStore((s) => s.items.find((i) => i.id === id));
  const addItem = useRentalStore((s) => s.addItem);
  const updateItem = useRentalStore((s) => s.updateItem);
  const toggleArchiveItem = useRentalStore((s) => s.toggleArchiveItem);
  const deleteItem = useRentalStore((s) => s.deleteItem);

  const [name, setName] = useState(existing?.name ?? '');
  const [category, setCategory] = useState(existing?.category ?? 'General');
  const [unitPrice, setUnitPrice] = useState(existing ? String(existing.unitPrice) : '');
  const [pricingUnit, setPricingUnit] = useState<PricingUnit>(existing?.pricingUnit ?? 'day');
  const [stockQty, setStockQty] = useState(existing?.stockQty ? String(existing.stockQty) : '');
  const [details, setDetails] = useState(existing?.details ?? '');

  if (!isNew && !existing) {
    return (
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
        <Text>Item not found.</Text>
      </View>
    );
  }

  const save = () => {
    const price = parseFloat(unitPrice);
    if (!name.trim() || !Number.isFinite(price) || price < 0) {
      notify('Invalid input', 'Enter a valid item name and price.');
      return;
    }

    const patch = {
      name: name.trim(),
      category: category.trim() || 'General',
      unitPrice: price,
      pricingUnit,
      stockQty: stockQty.trim() ? parseInt(stockQty, 10) || undefined : undefined,
      details: details.trim(),
    };

    if (isNew) addItem(patch);
    else if (existing) updateItem(existing.id, patch);

    router.back();
  };

  return (
    <ScrollView style={styles.container} contentContainerStyle={styles.content}>
      <View style={styles.inner}>
        <Text style={styles.label}>Item Name *</Text>
        <TextInput style={styles.input} value={name} onChangeText={setName} placeholder="e.g. Banquet Chair (White)" />

        <Text style={styles.label}>Category</Text>
        <TextInput style={styles.input} value={category} onChangeText={setCategory} placeholder="Seating, Tables, Tents..." />

        <Text style={styles.label}>Price *</Text>
        <TextInput style={styles.input} keyboardType="decimal-pad" value={unitPrice} onChangeText={setUnitPrice} placeholder="250" />

        <Text style={styles.label}>Pricing Unit</Text>
        <View style={styles.units}>
          {UNITS.map((u) => (
            <Pressable key={u} onPress={() => setPricingUnit(u)} style={[styles.chip, pricingUnit === u && styles.chipActive]}>
              <Text style={[styles.chipText, pricingUnit === u && styles.chipTextActive]}>Per {u}</Text>
            </Pressable>
          ))}
        </View>

        <Text style={styles.label}>Total Stock (optional)</Text>
        <TextInput style={styles.input} keyboardType="number-pad" value={stockQty} onChangeText={setStockQty} placeholder="e.g. 200" />

        <Text style={styles.label}>Details / Description</Text>
        <TextInput style={[styles.input, { minHeight: 72 }]} multiline value={details} onChangeText={setDetails} placeholder="Includes white cover..." />

        <Pressable style={styles.btn} onPress={save}>
          <Text style={styles.btnText}>{isNew ? 'Add Item to Library' : 'Save Changes'}</Text>
        </Pressable>

        {!isNew && existing && (
          <>
            <Pressable
              style={[styles.btn, styles.btnOutline, { marginTop: 10 }]}
              onPress={() => {
                toggleArchiveItem(existing.id);
                router.back();
              }}
            >
              <Text style={styles.btnOutlineText}>{existing.isArchived ? 'Unarchive Item' : 'Archive Item'}</Text>
            </Pressable>
            <Pressable
              style={[styles.btn, { backgroundColor: '#fee2e2', marginTop: 10 }]}
              onPress={() =>
                confirmAction(
                  'Delete Item',
                  'Remove this item from your library? Existing bills will keep their saved price snapshots.',
                  'Delete',
                  () => {
                    deleteItem(existing.id);
                    router.back();
                  },
                  true
                )
              }
            >
              <Text style={{ color: '#b91c1c', fontWeight: '700' }}>Delete Item</Text>
            </Pressable>
          </>
        )}
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#fff' },
  content: { padding: 16, alignItems: 'center', paddingBottom: 40 },
  inner: { width: '100%', maxWidth: 680 },
  label: { fontSize: 13, fontWeight: '600', color: '#374151', marginBottom: 4 },
  input: { backgroundColor: '#f9fafb', borderWidth: 1, borderColor: '#d1d5db', borderRadius: 8, padding: 10, marginBottom: 14 },
  units: { flexDirection: 'row', gap: 8, marginBottom: 14 },
  chip: { paddingHorizontal: 14, paddingVertical: 8, borderRadius: 999, backgroundColor: '#e5e7eb' },
  chipActive: { backgroundColor: '#1d4ed8' },
  chipText: { fontWeight: '600', color: '#374151' },
  chipTextActive: { color: '#fff' },
  btn: { backgroundColor: '#1d4ed8', paddingVertical: 14, borderRadius: 10, alignItems: 'center' },
  btnText: { color: '#fff', fontWeight: '700', fontSize: 15 },
  btnOutline: { backgroundColor: '#fff', borderWidth: 1, borderColor: '#6b7280' },
  btnOutlineText: { color: '#374151', fontWeight: '700' },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > components/BillForm.tsx
import React, { useMemo, useState } from 'react';
import {
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { useRouter } from 'expo-router';
import { Bill, BillDiscount, LineItem, PricingUnit, RentalItem } from '@/types/models';
import { useRentalStore } from '@/store/useRentalStore';
import { calcBillTotals, calcInclusiveDays, calcLineTotal, formatMoney, makeId } from '@/utils/money';
import { notify } from '@/utils/notify';
import { ItemPickerModal } from './ItemPickerModal';

interface Props {
  existingBill?: Bill;
  onSaved?: () => void;
}

export function BillForm({ existingBill, onSaved }: Props) {
  const router = useRouter();
  const settings = useRentalStore((s) => s.settings);
  const createBill = useRentalStore((s) => s.createBill);
  const updateBill = useRentalStore((s) => s.updateBill);

  const today = new Date().toISOString().slice(0, 10);

  const [customerName, setCustomerName] = useState(existingBill?.customer.name ?? '');
  const [customerPhone, setCustomerPhone] = useState(existingBill?.customer.phone ?? '');
  const [customerAddress, setCustomerAddress] = useState(existingBill?.customer.address ?? '');
  const [eventDate, setEventDate] = useState(existingBill?.eventDate ?? today);
  const [returnDate, setReturnDate] = useState(existingBill?.returnDate ?? today);
  const [rentalDays, setRentalDays] = useState(String(existingBill?.rentalDays ?? 1));
  const [notes, setNotes] = useState(existingBill?.notes ?? '');
  const [lineItems, setLineItems] = useState<LineItem[]>(existingBill?.lineItems ?? []);
  const [discountType, setDiscountType] = useState<'flat' | 'percent'>(
    existingBill?.discount.type ?? 'flat'
  );
  const [discountValue, setDiscountValue] = useState(String(existingBill?.discount.value ?? 0));
  const [deliveryFee, setDeliveryFee] = useState(String(existingBill?.deliveryFee ?? 0));
  const [securityDeposit, setSecurityDeposit] = useState(
    String(existingBill?.securityDeposit ?? 0)
  );
  const [advancePaid, setAdvancePaid] = useState(String(existingBill?.advancePaid ?? 0));
  const [pickerOpen, setPickerOpen] = useState(false);

  const num = (s: string) => {
    const n = parseFloat(s);
    return Number.isFinite(n) && n >= 0 ? n : 0;
  };

  const handleDateChange = (nextEvent: string, nextReturn: string) => {
    setEventDate(nextEvent);
    setReturnDate(nextReturn);
    const computed = calcInclusiveDays(nextEvent.trim(), nextReturn.trim());
    if (computed !== null) {
      setRentalDays(String(computed));
    }
  };

  const discount: BillDiscount = { type: discountType, value: num(discountValue) };

  const totals = useMemo(
    () =>
      calcBillTotals(
        lineItems,
        discount,
        num(deliveryFee),
        num(securityDeposit),
        num(advancePaid)
      ),
    [lineItems, discountType, discountValue, deliveryFee, securityDeposit, advancePaid]
  );

  const addCatalogItem = (item: RentalItem) => {
    const days = Math.max(1, Math.round(num(rentalDays)));
    setLineItems((prev) => [
      ...prev,
      {
        id: makeId('li'),
        sourceItemId: item.id,
        nameSnapshot: item.name,
        detailsSnapshot: item.details,
        unitPriceSnapshot: item.unitPrice,
        pricingUnitSnapshot: item.pricingUnit,
        quantity: 1,
        days,
      },
    ]);
  };

  const addCustomCharge = () => {
    setLineItems((prev) => [
      ...prev,
      {
        id: makeId('li'),
        sourceItemId: null,
        nameSnapshot: 'Custom Charge',
        detailsSnapshot: '',
        unitPriceSnapshot: 0,
        pricingUnitSnapshot: 'flat' as PricingUnit,
        quantity: 1,
        days: 1,
      },
    ]);
  };

  const updateLine = (id: string, patch: Partial<LineItem>) => {
    setLineItems((prev) => prev.map((l) => (l.id === id ? { ...l, ...patch } : l)));
  };

  const removeLine = (id: string) => {
    setLineItems((prev) => prev.filter((l) => l.id !== id));
  };

  const save = (openPreview: boolean) => {
    if (!customerName.trim()) {
      notify('Missing customer', 'Please enter the customer name.');
      return;
    }
    if (lineItems.length === 0) {
      notify('No items', 'Add at least one item to the bill.');
      return;
    }

    const payload = {
      status: existingBill?.status ?? 'quotation',
      eventDate: eventDate.trim(),
      returnDate: returnDate.trim(),
      rentalDays: Math.max(1, Math.round(num(rentalDays))),
      customer: {
        name: customerName.trim(),
        phone: customerPhone.trim(),
        address: customerAddress.trim(),
      },
      lineItems,
      discount,
      deliveryFee: num(deliveryFee),
      securityDeposit: num(securityDeposit),
      advancePaid: num(advancePaid),
      notes: notes.trim(),
    };

    const targetId = existingBill
      ? (updateBill(existingBill.id, payload), existingBill.id)
      : createBill(payload).id;

    onSaved?.();

    if (openPreview) {
      router.replace(`/bill/preview/${targetId}`);
    } else {
      router.replace(`/bill/${targetId}`);
    }
  };

  const fmt = (n: number) => formatMoney(n, settings.currency, settings.decimals);

  return (
    <ScrollView style={styles.container} contentContainerStyle={styles.content}>
      <View style={styles.inner}>
        <View style={styles.card}>
          <Text style={styles.cardTitle}>Customer & Event</Text>
          <Text style={styles.label}>Customer Name *</Text>
          <TextInput style={styles.input} value={customerName} onChangeText={setCustomerName} placeholder="e.g. Nimal Perera" />
          <Text style={styles.label}>Phone / WhatsApp</Text>
          <TextInput style={styles.input} value={customerPhone} onChangeText={setCustomerPhone} keyboardType="phone-pad" placeholder="+94 77 123 4567" />
          <Text style={styles.label}>Address / Venue</Text>
          <TextInput style={styles.input} value={customerAddress} onChangeText={setCustomerAddress} placeholder="Venue address" />
          <View style={styles.row}>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Event Date</Text>
              <TextInput
                style={styles.input}
                value={eventDate}
                onChangeText={(t) => handleDateChange(t, returnDate)}
                placeholder="YYYY-MM-DD"
              />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Return Date</Text>
              <TextInput
                style={styles.input}
                value={returnDate}
                onChangeText={(t) => handleDateChange(eventDate, t)}
                placeholder="YYYY-MM-DD"
              />
            </View>
            <View style={{ width: 68 }}>
              <Text style={styles.label}>Days</Text>
              <TextInput style={styles.input} value={rentalDays} onChangeText={setRentalDays} keyboardType="number-pad" />
            </View>
          </View>
        </View>

        <View style={styles.card}>
          <View style={styles.cardHeader}>
            <Text style={[styles.cardTitle, { marginBottom: 0 }]}>Items ({lineItems.length})</Text>
            <View style={{ flexDirection: 'row', gap: 8 }}>
              <Pressable style={styles.smallBtn} onPress={() => setPickerOpen(true)}>
                <Text style={styles.smallBtnText}>+ Library</Text>
              </Pressable>
              <Pressable style={[styles.smallBtn, styles.smallBtnOutline]} onPress={addCustomCharge}>
                <Text style={styles.smallBtnOutlineText}>+ Custom</Text>
              </Pressable>
            </View>
          </View>

          {lineItems.length === 0 ? (
            <Text style={styles.empty}>Tap "+ Library" to add rental items.</Text>
          ) : (
            lineItems.map((line) => (
              <View key={line.id} style={styles.lineCard}>
                <View style={styles.cardHeader}>
                  <TextInput
                    style={[styles.input, { flex: 1, fontWeight: '600', marginBottom: 0 }]}
                    value={line.nameSnapshot}
                    onChangeText={(t) => updateLine(line.id, { nameSnapshot: t })}
                  />
                  <Pressable onPress={() => removeLine(line.id)} style={{ paddingLeft: 10 }}>
                    <Text style={{ color: '#b91c1c', fontWeight: '700' }}>Remove</Text>
                  </Pressable>
                </View>
                <View style={[styles.row, { marginTop: 8 }]}>
                  <View style={{ flex: 1 }}>
                    <Text style={styles.miniLabel}>Qty</Text>
                    <TextInput
                      style={styles.input}
                      keyboardType="number-pad"
                      value={String(line.quantity)}
                      onChangeText={(t) => updateLine(line.id, { quantity: Math.max(0, Math.round(num(t))) })}
                    />
                  </View>
                  {line.pricingUnitSnapshot === 'day' && (
                    <View style={{ flex: 1 }}>
                      <Text style={styles.miniLabel}>Days</Text>
                      <TextInput
                        style={styles.input}
                        keyboardType="number-pad"
                        value={String(line.days)}
                        onChangeText={(t) => updateLine(line.id, { days: Math.max(1, Math.round(num(t))) })}
                      />
                    </View>
                  )}
                  <View style={{ flex: 1.4 }}>
                    <Text style={styles.miniLabel}>Rate ({settings.currency})</Text>
                    <TextInput
                      style={styles.input}
                      keyboardType="decimal-pad"
                      value={String(line.unitPriceSnapshot)}
                      onChangeText={(t) => updateLine(line.id, { unitPriceSnapshot: num(t) })}
                    />
                  </View>
                </View>
                <TextInput
                  style={[styles.input, { fontSize: 12, paddingVertical: 6, marginBottom: 6 }]}
                  value={line.detailsSnapshot}
                  onChangeText={(t) => updateLine(line.id, { detailsSnapshot: t })}
                  placeholder="Optional line notes / details"
                />
                <Text style={styles.lineTotal}>{fmt(calcLineTotal(line))}</Text>
              </View>
            ))
          )}
        </View>

        <View style={styles.card}>
          <Text style={styles.cardTitle}>Totals & Payment</Text>
          <View style={styles.row}>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Discount ({discountType === 'percent' ? '%' : settings.currency})</Text>
              <TextInput style={styles.input} keyboardType="decimal-pad" value={discountValue} onChangeText={setDiscountValue} />
            </View>
            <Pressable
              style={styles.toggleBtn}
              onPress={() => setDiscountType((t) => (t === 'flat' ? 'percent' : 'flat'))}
            >
              <Text style={styles.toggleBtnText}>{discountType === 'flat' ? 'Flat' : '%'}</Text>
            </Pressable>
          </View>
          <View style={styles.row}>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Delivery Fee</Text>
              <TextInput style={styles.input} keyboardType="decimal-pad" value={deliveryFee} onChangeText={setDeliveryFee} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Deposit</Text>
              <TextInput style={styles.input} keyboardType="decimal-pad" value={securityDeposit} onChangeText={setSecurityDeposit} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={styles.label}>Advance Paid</Text>
              <TextInput style={styles.input} keyboardType="decimal-pad" value={advancePaid} onChangeText={setAdvancePaid} />
            </View>
          </View>
          <Text style={styles.label}>Notes / Setup Instructions</Text>
          <TextInput style={[styles.input, { minHeight: 60 }]} multiline value={notes} onChangeText={setNotes} placeholder="Setup time, special requests..." />

          <View style={styles.summaryBox}>
            <SummaryRow label="Subtotal" value={fmt(totals.subtotal)} />
            {totals.discountAmount > 0 && <SummaryRow label="Discount" value={`- ${fmt(totals.discountAmount)}`} />}
            {num(deliveryFee) > 0 && <SummaryRow label="Delivery / Setup" value={fmt(num(deliveryFee))} />}
            <SummaryRow label="Rental Total" value={fmt(totals.rentalTotal)} bold />
            {num(securityDeposit) > 0 && <SummaryRow label="Refundable Deposit" value={fmt(num(securityDeposit))} />}
            {num(advancePaid) > 0 && <SummaryRow label="Advance Paid" value={`- ${fmt(num(advancePaid))}`} />}
            <SummaryRow label="Balance Due" value={fmt(totals.balanceDue)} accent />
          </View>
        </View>

        <View style={styles.actions}>
          <Pressable style={[styles.btn, styles.btnOutline]} onPress={() => save(false)}>
            <Text style={styles.btnOutlineText}>Save Bill</Text>
          </Pressable>
          <Pressable style={styles.btn} onPress={() => save(true)}>
            <Text style={styles.btnText}>Save & Preview PDF</Text>
          </Pressable>
        </View>
      </View>

      <ItemPickerModal visible={pickerOpen} onClose={() => setPickerOpen(false)} onPick={addCatalogItem} />
    </ScrollView>
  );
}

function SummaryRow({ label, value, bold, accent }: { label: string; value: string; bold?: boolean; accent?: boolean }) {
  return (
    <View style={{ flexDirection: 'row', justifyContent: 'space-between', paddingVertical: 4 }}>
      <Text style={{ fontWeight: bold || accent ? '700' : '400', color: accent ? '#1d4ed8' : '#111827' }}>{label}</Text>
      <Text style={{ fontWeight: bold || accent ? '700' : '500', color: accent ? '#1d4ed8' : '#111827' }}>{value}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#f3f4f6' },
  content: { padding: 14, paddingBottom: 40, alignItems: 'center' },
  inner: { width: '100%', maxWidth: 840, gap: 12 },
  card: { backgroundColor: '#fff', borderRadius: 12, padding: 14, borderWidth: 1, borderColor: '#e5e7eb' },
  cardHeader: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 },
  cardTitle: { fontSize: 16, fontWeight: '700', color: '#111827', marginBottom: 8 },
  label: { fontSize: 12, fontWeight: '600', color: '#374151', marginBottom: 4 },
  miniLabel: { fontSize: 11, color: '#6b7280', marginBottom: 2 },
  input: { backgroundColor: '#f9fafb', borderWidth: 1, borderColor: '#d1d5db', borderRadius: 8, paddingHorizontal: 10, paddingVertical: 8, marginBottom: 10, fontSize: 14 },
  row: { flexDirection: 'row', gap: 8, alignItems: 'flex-end' },
  smallBtn: { backgroundColor: '#1d4ed8', paddingHorizontal: 12, paddingVertical: 6, borderRadius: 8 },
  smallBtnText: { color: '#fff', fontWeight: '600', fontSize: 12 },
  smallBtnOutline: { backgroundColor: '#fff', borderWidth: 1, borderColor: '#1d4ed8' },
  smallBtnOutlineText: { color: '#1d4ed8', fontWeight: '600', fontSize: 12 },
  lineCard: { borderWidth: 1, borderColor: '#e5e7eb', borderRadius: 10, padding: 10, marginBottom: 8, backgroundColor: '#fafafa' },
  lineTotal: { textAlign: 'right', fontWeight: '700', color: '#1d4ed8', fontSize: 14 },
  empty: { color: '#6b7280', textAlign: 'center', paddingVertical: 16 },
  toggleBtn: { backgroundColor: '#e5e7eb', paddingHorizontal: 14, paddingVertical: 10, borderRadius: 8, marginBottom: 10 },
  toggleBtnText: { fontWeight: '700', color: '#111827' },
  summaryBox: { marginTop: 8, paddingTop: 10, borderTopWidth: 1, borderColor: '#e5e7eb' },
  actions: { flexDirection: 'row', gap: 10 },
  btn: { flex: 1, backgroundColor: '#1d4ed8', paddingVertical: 14, borderRadius: 10, alignItems: 'center' },
  btnText: { color: '#fff', fontWeight: '700', fontSize: 15 },
  btnOutline: { backgroundColor: '#fff', borderWidth: 1, borderColor: '#1d4ed8' },
  btnOutlineText: { color: '#1d4ed8', fontWeight: '700', fontSize: 15 },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > components/ItemPickerModal.tsx
import React, { useMemo, useState } from 'react';
import {
  FlatList,
  Modal,
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import { RentalItem } from '@/types/models';
import { useRentalStore } from '@/store/useRentalStore';
import { formatMoney } from '@/utils/money';

interface Props {
  visible: boolean;
  onClose: () => void;
  onPick: (item: RentalItem) => void;
}

export function ItemPickerModal({ visible, onClose, onPick }: Props) {
  const items = useRentalStore((s) => s.items);
  const settings = useRentalStore((s) => s.settings);
  const [query, setQuery] = useState('');

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return items.filter(
      (i) =>
        !i.isArchived &&
        (!q ||
          i.name.toLowerCase().includes(q) ||
          i.category.toLowerCase().includes(q))
    );
  }, [items, query]);

  return (
    <Modal visible={visible} animationType="slide" onRequestClose={onClose}>
      <SafeAreaProvider>
        <SafeAreaView style={styles.safe}>
          <View style={styles.header}>
            <Text style={styles.title}>Select Item</Text>
            <Pressable onPress={onClose}>
              <Text style={styles.close}>Close</Text>
            </Pressable>
          </View>
          <TextInput
            style={styles.search}
            placeholder="Search items..."
            value={query}
            onChangeText={setQuery}
          />
          <FlatList
            data={filtered}
            keyExtractor={(i) => i.id}
            contentContainerStyle={styles.list}
            ListEmptyComponent={
              <Text style={styles.empty}>
                No active items found. Add items in the Items tab or load sample items in Settings.
              </Text>
            }
            renderItem={({ item }) => (
              <Pressable
                style={styles.row}
                onPress={() => {
                  onPick(item);
                  onClose();
                }}
              >
                <View style={{ flex: 1 }}>
                  <Text style={styles.name}>{item.name}</Text>
                  <Text style={styles.meta}>
                    {item.category} • per {item.pricingUnit}
                    {item.stockQty ? ` • Stock: ${item.stockQty}` : ''}
                  </Text>
                </View>
                <Text style={styles.price}>
                  {formatMoney(item.unitPrice, settings.currency, settings.decimals)}
                </Text>
              </Pressable>
            )}
          />
        </SafeAreaView>
      </SafeAreaProvider>
    </Modal>
  );
}

const styles = StyleSheet.create({
  safe: { flex: 1, backgroundColor: '#f9fafb' },
  header: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    padding: 16,
    borderBottomWidth: 1,
    borderColor: '#e5e7eb',
    backgroundColor: '#fff',
  },
  title: { fontSize: 18, fontWeight: '700', color: '#111827' },
  close: { fontSize: 15, fontWeight: '600', color: '#1d4ed8' },
  search: {
    margin: 16,
    paddingHorizontal: 14,
    paddingVertical: 10,
    backgroundColor: '#fff',
    borderRadius: 10,
    borderWidth: 1,
    borderColor: '#d1d5db',
  },
  list: { paddingHorizontal: 16, paddingBottom: 24, gap: 10 },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: '#fff',
    padding: 14,
    borderRadius: 12,
    borderWidth: 1,
    borderColor: '#e5e7eb',
  },
  name: { fontSize: 15, fontWeight: '600', color: '#111827' },
  meta: { fontSize: 12, color: '#6b7280', marginTop: 2 },
  price: { fontSize: 14, fontWeight: '700', color: '#1d4ed8', marginLeft: 10 },
  empty: { textAlign: 'center', color: '#6b7280', marginTop: 32, paddingHorizontal: 24 },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > components/QuotationPreview.tsx
import React from 'react';
import { StyleSheet, View } from 'react-native';
import { WebView } from 'react-native-webview';

export function QuotationPreview({ html }: { html: string }) {
  return (
    <View style={styles.container}>
      <WebView source={{ html }} style={styles.webview} originWhitelist={['*']} />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#fff' },
  webview: { flex: 1, backgroundColor: '#fff' },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > components/QuotationPreview.web.tsx
import React from 'react';
import { StyleSheet, View } from 'react-native';

export function QuotationPreview({ html }: { html: string }) {
  return (
    <View style={styles.container}>
      <iframe
        title="Quotation Preview"
        srcDoc={html}
        style={{ width: '100%', height: '100%', border: 'none', backgroundColor: '#fff' }}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#fff' },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > components/StatusBadge.tsx
import React from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { BillStatus } from '@/types/models';

const COLORS: Record<BillStatus, { bg: string; text: string; label: string }> = {
  quotation: { bg: '#dbeafe', text: '#1d4ed8', label: 'Quotation' },
  confirmed: { bg: '#dcfce7', text: '#15803d', label: 'Confirmed' },
  returned: { bg: '#f3f4f6', text: '#374151', label: 'Returned' },
  cancelled: { bg: '#fee2e2', text: '#b91c1c', label: 'Cancelled' },
};

export function StatusBadge({ status }: { status: BillStatus }) {
  const c = COLORS[status];
  return (
    <View style={[styles.badge, { backgroundColor: c.bg }]}>
      <Text style={[styles.text, { color: c.text }]}>{c.label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  badge: { paddingHorizontal: 10, paddingVertical: 4, borderRadius: 999 },
  text: { fontSize: 11, fontWeight: '700', textTransform: 'uppercase' },
});
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > eas.json
{
  "cli": {
    "version": ">= 16.0.0",
    "appVersionSource": "local"
  },
  "build": {
    "preview": {
      "android": {
        "buildType": "apk"
      }
    },
    "production": {}
  }
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > package.json
{
  "name": "rental-quotation-app",
  "main": "expo-router/entry",
  "version": "1.0.0",
  "scripts": {
    "start": "expo start",
    "android": "expo start --android",
    "web": "expo start --web",
    "export:web": "expo export --platform web",
    "typecheck": "tsc --noEmit"
  },
  "dependencies": {
    "@expo/vector-icons": "^15.0.2",
    "@react-native-async-storage/async-storage": "2.2.1",
    "expo": "~58.0.26",
    "expo-constants": "~58.0.16",
    "expo-document-picker": "~58.0.4",
    "expo-file-system": "~58.0.12",
    "expo-image-picker": "~58.0.13",
    "expo-linking": "~58.0.17",
    "expo-print": "~58.0.8",
    "expo-router": "~58.0.32",
    "expo-sharing": "~58.0.12",
    "expo-status-bar": "~58.0.5",
    "react": "19.3.0",
    "react-dom": "19.3.0",
    "react-native": "0.88.1",
    "react-native-safe-area-context": "~5.9.1",
    "react-native-screens": "~4.30.1",
    "react-native-web": "~0.21.4",
    "react-native-webview": "14.0.1",
    "zustand": "^5.1.1"
  },
  "devDependencies": {
    "@babel/core": "^7.26.0",
    "@types/react": "~19.3.0",
    "typescript": "^5.9.0"
  },
  "private": true
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > store/storage.ts
import { Platform } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import type { StateStorage } from 'zustand/middleware';

const isWebServer = Platform.OS === 'web' && typeof window === 'undefined';

export const zustandStorage: StateStorage = {
  getItem: async (name) => {
    if (isWebServer) return null;
    return await AsyncStorage.getItem(name);
  },
  setItem: async (name, value) => {
    if (isWebServer) return;
    await AsyncStorage.setItem(name, value);
  },
  removeItem: async (name) => {
    if (isWebServer) return;
    await AsyncStorage.removeItem(name);
  },
};
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > store/useRentalStore.ts
import { create } from 'zustand';
import { persist, createJSONStorage } from 'zustand/middleware';
import {
  AppBackupPayload,
  Bill,
  BillStatus,
  DEFAULT_SETTINGS,
  RentalItem,
  StoreSettings,
} from '@/types/models';
import { generateQuoteNumber, makeId } from '@/utils/money';
import { SAMPLE_RENTAL_ITEMS } from '@/utils/sampleData';
import { zustandStorage } from './storage';

type NewItemInput = Omit<RentalItem, 'id' | 'updatedAt' | 'isArchived'>;
type NewBillInput = Omit<Bill, 'id' | 'quoteNumber' | 'createdAt' | 'updatedAt'>;

interface RentalStore {
  items: RentalItem[];
  bills: Bill[];
  settings: StoreSettings;
  _hasHydrated: boolean;
  setHasHydrated: (state: boolean) => void;
  addItem: (input: NewItemInput) => RentalItem;
  loadSampleItems: () => number;
  updateItem: (id: string, patch: Partial<NewItemInput>) => void;
  toggleArchiveItem: (id: string) => void;
  deleteItem: (id: string) => void;
  createBill: (input: NewBillInput) => Bill;
  updateBill: (id: string, patch: Partial<Omit<Bill, 'id' | 'createdAt'>>) => void;
  setBillStatus: (id: string, status: BillStatus) => void;
  duplicateBill: (id: string) => Bill | null;
  deleteBill: (id: string) => void;
  updateSettings: (patch: Partial<StoreSettings>) => void;
  buildBackupPayload: () => AppBackupPayload;
  restoreBackupPayload: (payload: AppBackupPayload) => void;
}

export const useRentalStore = create<RentalStore>()(
  persist(
    (set, get) => ({
      items: [],
      bills: [],
      settings: DEFAULT_SETTINGS,
      _hasHydrated: false,

      setHasHydrated: (state) => set({ _hasHydrated: state }),

      addItem: (input) => {
        const item: RentalItem = {
          ...input,
          id: makeId('itm'),
          isArchived: false,
          updatedAt: new Date().toISOString(),
        };
        set((state) => ({ items: [item, ...state.items] }));
        return item;
      },

      loadSampleItems: () => {
        const existingNames = new Set(get().items.map((i) => i.name.trim().toLowerCase()));
        const now = new Date().toISOString();
        const additions: RentalItem[] = SAMPLE_RENTAL_ITEMS
          .filter((seed) => !existingNames.has(seed.name.trim().toLowerCase()))
          .map((seed) => ({
            ...seed,
            id: makeId('itm'),
            isArchived: false,
            updatedAt: now,
          }));

        if (additions.length > 0) {
          set((state) => ({ items: [...additions, ...state.items] }));
        }
        return additions.length;
      },

      updateItem: (id, patch) =>
        set((state) => ({
          items: state.items.map((item) =>
            item.id === id ? { ...item, ...patch, updatedAt: new Date().toISOString() } : item
          ),
        })),

      toggleArchiveItem: (id) =>
        set((state) => ({
          items: state.items.map((item) =>
            item.id === id
              ? { ...item, isArchived: !item.isArchived, updatedAt: new Date().toISOString() }
              : item
          ),
        })),

      deleteItem: (id) =>
        set((state) => ({
          items: state.items.filter((item) => item.id !== id),
        })),

      createBill: (input) => {
        const now = new Date().toISOString();
        const { settings } = get();
        const bill: Bill = {
          ...input,
          id: makeId('bill'),
          quoteNumber: generateQuoteNumber(settings.quotePrefix, settings.nextQuoteSeq),
          createdAt: now,
          updatedAt: now,
        };
        set((state) => ({
          bills: [bill, ...state.bills],
          settings: { ...state.settings, nextQuoteSeq: state.settings.nextQuoteSeq + 1 },
        }));
        return bill;
      },

      updateBill: (id, patch) =>
        set((state) => ({
          bills: state.bills.map((bill) =>
            bill.id === id ? { ...bill, ...patch, updatedAt: new Date().toISOString() } : bill
          ),
        })),

      setBillStatus: (id, status) => get().updateBill(id, { status }),

      duplicateBill: (id) => {
        const original = get().bills.find((b) => b.id === id);
        if (!original) return null;
        return get().createBill({
          status: 'quotation',
          eventDate: original.eventDate,
          returnDate: original.returnDate,
          rentalDays: original.rentalDays,
          customer: { ...original.customer },
          lineItems: original.lineItems.map((line) => ({ ...line, id: makeId('li') })),
          discount: { ...original.discount },
          deliveryFee: original.deliveryFee,
          securityDeposit: original.securityDeposit,
          advancePaid: 0,
          notes: original.notes,
        });
      },

      deleteBill: (id) =>
        set((state) => ({
          bills: state.bills.filter((bill) => bill.id !== id),
        })),

      updateSettings: (patch) =>
        set((state) => ({ settings: { ...state.settings, ...patch } })),

      buildBackupPayload: () => ({
        schemaVersion: 1,
        exportedAt: new Date().toISOString(),
        items: get().items,
        bills: get().bills,
        settings: get().settings,
      }),

      restoreBackupPayload: (payload) =>
        set({
          items: Array.isArray(payload.items) ? payload.items : [],
          bills: Array.isArray(payload.bills) ? payload.bills : [],
          settings: { ...DEFAULT_SETTINGS, ...payload.settings },
        }),
    }),
    {
      name: 'rental-app-store-v1',
      storage: createJSONStorage(() => zustandStorage),
      partialize: (state) => ({
        items: state.items,
        bills: state.bills,
        settings: state.settings,
      }),
      onRehydrateStorage: () => (state) => {
        state?.setHasHydrated(true);
      },
    }
  )
);
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > tsconfig.json
{
  "extends": "expo/tsconfig.base",
  "compilerOptions": {
    "strict": true,
    "paths": {
      "@/*": [
        "./*"
      ]
    }
  },
  "include": [
    "**/*.ts",
    "**/*.tsx"
  ]
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > types/models.ts
export type PricingUnit = 'day' | 'event' | 'flat';

export type BillStatus = 'quotation' | 'confirmed' | 'returned' | 'cancelled';

export interface RentalItem {
  id: string;
  name: string;
  category: string;
  unitPrice: number;
  pricingUnit: PricingUnit;
  details: string;
  stockQty?: number;
  isArchived: boolean;
  updatedAt: string;
}

export interface CustomerInfo {
  name: string;
  phone: string;
  address: string;
}

export interface LineItem {
  id: string;
  sourceItemId: string | null;
  nameSnapshot: string;
  detailsSnapshot: string;
  unitPriceSnapshot: number;
  pricingUnitSnapshot: PricingUnit;
  quantity: number;
  days: number;
}

export interface BillDiscount {
  type: 'flat' | 'percent';
  value: number;
}

export interface Bill {
  id: string;
  quoteNumber: string;
  status: BillStatus;
  createdAt: string;
  updatedAt: string;
  eventDate: string;
  returnDate: string;
  rentalDays: number;
  customer: CustomerInfo;
  lineItems: LineItem[];
  discount: BillDiscount;
  deliveryFee: number;
  securityDeposit: number;
  advancePaid: number;
  notes: string;
}

export interface StoreSettings {
  companyName: string;
  tagline: string;
  address: string;
  phone: string;
  email: string;
  regNumber: string;
  logoBase64: string | null;
  currency: string;
  decimals: 0 | 2;
  quotePrefix: string;
  nextQuoteSeq: number;
  quotationTerms: string;
  footerNote: string;
}

export interface AppBackupPayload {
  schemaVersion: 1;
  exportedAt: string;
  items: RentalItem[];
  bills: Bill[];
  settings: StoreSettings;
}

export const DEFAULT_SETTINGS: StoreSettings = {
  companyName: 'Your Rental Company',
  tagline: 'Event & Function Equipment Rentals',
  address: '123 Main Street, Colombo',
  phone: '+94 77 000 0000',
  email: 'bookings@example.com',
  regNumber: '',
  logoBase64: null,
  currency: 'LKR',
  decimals: 2,
  quotePrefix: 'QT',
  nextQuoteSeq: 1,
  quotationTerms:
    '1. 50% advance payment is required to confirm the booking.\n2. Balance and refundable deposit are payable on delivery.\n3. Missing or damaged items will be charged at replacement cost.',
  footerNote: 'Thank you for your business!',
};
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > utils/backup.ts
import { Platform } from 'react-native';
import * as Sharing from 'expo-sharing';
import * as DocumentPicker from 'expo-document-picker';
import { AppBackupPayload } from '@/types/models';

export async function exportBackupJson(payload: AppBackupPayload): Promise<void> {
  const json = JSON.stringify(payload, null, 2);
  const filename = `rental-backup-${new Date().toISOString().slice(0, 10)}.json`;

  if (Platform.OS === 'web') {
    const blob = new Blob([json], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
    return;
  }

  const { File, Paths } = await import('expo-file-system');
  const file = new File(Paths.document, filename);
  if (!file.exists) {
    file.create();
  }
  file.write(json);

  if (await Sharing.isAvailableAsync()) {
    await Sharing.shareAsync(file.uri, {
      mimeType: 'application/json',
      dialogTitle: 'Save Rental App Backup',
    });
  }
}

export async function importBackupJson(): Promise<AppBackupPayload | null> {
  const result = await DocumentPicker.getDocumentAsync({
    type: ['application/json', 'text/plain'],
    copyToCacheDirectory: true,
  });

  if (result.canceled || !result.assets?.[0]) return null;
  const asset = result.assets[0];

  let raw = '';
  if (Platform.OS === 'web') {
    const res = await fetch(asset.uri);
    raw = await res.text();
  } else {
    const { File } = await import('expo-file-system');
    const file = new File(asset.uri);
    raw = await file.text();
  }

  const parsed = JSON.parse(raw) as AppBackupPayload;
  if (!parsed || typeof parsed !== 'object' || !Array.isArray(parsed.items) || !Array.isArray(parsed.bills)) {
    throw new Error('Invalid backup file format. Expected items and bills arrays.');
  }
  return parsed;
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > utils/money.ts
import { Bill, BillDiscount, LineItem } from '@/types/models';

export const makeId = (prefix: string): string =>
  `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 7)}`;

export const generateQuoteNumber = (prefix: string, seq: number): string => {
  const year = new Date().getFullYear();
  return `${prefix.trim().toUpperCase() || 'QT'}-${year}-${String(seq).padStart(3, '0')}`;
};

const round2 = (n: number): number => Math.round((n + Number.EPSILON) * 100) / 100;

export const calcLineTotal = (line: LineItem): number => {
  const qty = Math.max(0, line.quantity);
  const price = Math.max(0, line.unitPriceSnapshot);
  const days = Math.max(1, line.days);

  if (line.pricingUnitSnapshot === 'flat') return round2(price);
  if (line.pricingUnitSnapshot === 'event') return round2(qty * price);
  return round2(qty * price * days);
};

export interface BillTotals {
  subtotal: number;
  discountAmount: number;
  rentalTotal: number;
  totalWithDeposit: number;
  balanceDue: number;
}

export const calcBillTotals = (
  lineItems: LineItem[],
  discount: BillDiscount,
  deliveryFee: number,
  securityDeposit: number,
  advancePaid: number
): BillTotals => {
  const subtotal = round2(lineItems.reduce((sum, item) => sum + calcLineTotal(item), 0));

  const rawDiscount =
    discount.type === 'percent'
      ? subtotal * (Math.min(100, Math.max(0, discount.value)) / 100)
      : Math.max(0, discount.value);

  const discountAmount = round2(Math.min(subtotal, rawDiscount));
  const rentalTotal = round2(subtotal - discountAmount + Math.max(0, deliveryFee));
  const totalWithDeposit = round2(rentalTotal + Math.max(0, securityDeposit));
  const balanceDue = round2(Math.max(0, totalWithDeposit - Math.max(0, advancePaid)));

  return { subtotal, discountAmount, rentalTotal, totalWithDeposit, balanceDue };
};

export const formatMoney = (amount: number, currency: string, decimals: 0 | 2 = 2): string => {
  const formatted = amount.toLocaleString('en-US', {
    minimumFractionDigits: decimals,
    maximumFractionDigits: decimals,
  });
  return `${currency} ${formatted}`;
};

export const calcBillTotalForList = (bill: Bill): BillTotals =>
  calcBillTotals(
    bill.lineItems,
    bill.discount,
    bill.deliveryFee,
    bill.securityDeposit,
    bill.advancePaid
  );

export const calcInclusiveDays = (startIso: string, endIso: string): number | null => {
  const datePattern = /^\d{4}-\d{2}-\d{2}$/;
  if (!datePattern.test(startIso) || !datePattern.test(endIso)) return null;
  const start = new Date(`${startIso}T00:00:00Z`).getTime();
  const end = new Date(`${endIso}T00:00:00Z`).getTime();
  if (!Number.isFinite(start) || !Number.isFinite(end) || end < start) return null;
  return Math.max(1, Math.round((end - start) / 86400000) + 1);
};
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > utils/notify.ts
import { Alert, Platform } from 'react-native';

export function notify(title: string, message: string): void {
  if (Platform.OS === 'web' && typeof window !== 'undefined') {
    window.alert(`${title}\n\n${message}`);
    return;
  }
  Alert.alert(title, message);
}

export function confirmAction(
  title: string,
  message: string,
  confirmLabel: string,
  onConfirm: () => void,
  destructive = false
): void {
  if (Platform.OS === 'web' && typeof window !== 'undefined') {
    if (window.confirm(`${title}\n\n${message}`)) {
      onConfirm();
    }
    return;
  }
  Alert.alert(title, message, [
    { text: 'Cancel', style: 'cancel' },
    {
      text: confirmLabel,
      style: destructive ? 'destructive' : 'default',
      onPress: onConfirm,
    },
  ]);
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > utils/quotationExport.ts
import { Linking, Platform } from 'react-native';
import * as Print from 'expo-print';
import * as Sharing from 'expo-sharing';
import { Bill, StoreSettings } from '@/types/models';
import { buildQuotationHtml, buildWhatsAppSummaryText } from './quotationHtml';

export async function exportQuotationPdf(bill: Bill, settings: StoreSettings): Promise<void> {
  const html = buildQuotationHtml(bill, settings);

  if (Platform.OS === 'web') {
    await Print.printAsync({ html });
    return;
  }

  const { uri } = await Print.printToFileAsync({ html });
  const canShare = await Sharing.isAvailableAsync();

  if (canShare) {
    await Sharing.shareAsync(uri, {
      mimeType: 'application/pdf',
      dialogTitle: `Share ${bill.quoteNumber}`,
      UTI: 'com.adobe.pdf',
    });
  } else {
    await Print.printAsync({ uri });
  }
}

export async function shareWhatsAppSummary(bill: Bill, settings: StoreSettings): Promise<void> {
  const message = encodeURIComponent(buildWhatsAppSummaryText(bill, settings));
  const rawDigits = bill.customer.phone.replace(/[^\d]/g, '');
  const url = rawDigits
    ? `https://wa.me/${rawDigits}?text=${message}`
    : `https://wa.me/?text=${message}`;
  await Linking.openURL(url);
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > utils/quotationHtml.ts
import { Bill, StoreSettings } from '@/types/models';
import { calcBillTotals, calcLineTotal, formatMoney } from './money';

const escapeHtml = (value: string): string =>
  value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

const nl2br = (value: string): string => escapeHtml(value).replaceAll('\n', '<br />');

export function buildQuotationHtml(bill: Bill, settings: StoreSettings): string {
  const { currency, decimals } = settings;
  const fmt = (n: number) => formatMoney(n, currency, decimals);
  const totals = calcBillTotals(
    bill.lineItems,
    bill.discount,
    bill.deliveryFee,
    bill.securityDeposit,
    bill.advancePaid
  );

  const issueDate = bill.createdAt.slice(0, 10);

  const rowsHtml = bill.lineItems
    .map((line, i) => {
      const unitLabel =
        line.pricingUnitSnapshot === 'day'
          ? `${line.days} day${line.days === 1 ? '' : 's'}`
          : line.pricingUnitSnapshot === 'event'
            ? 'Per event'
            : 'Flat';

      return `
        <tr>
          <td class="num">${i + 1}</td>
          <td>
            <strong>${escapeHtml(line.nameSnapshot)}</strong>
            ${line.detailsSnapshot ? `<div class="muted">${escapeHtml(line.detailsSnapshot)}</div>` : ''}
          </td>
          <td class="num">${line.pricingUnitSnapshot === 'flat' ? '—' : line.quantity}</td>
          <td class="center">${unitLabel}</td>
          <td class="num">${fmt(line.unitPriceSnapshot)}</td>
          <td class="num strong">${fmt(calcLineTotal(line))}</td>
        </tr>
      `;
    })
    .join('');

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Quotation ${escapeHtml(bill.quoteNumber)}</title>
  <style>
    @page { size: A4; margin: 16mm; }
    * { box-sizing: border-box; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif;
      color: #1f2937;
      font-size: 12px;
      line-height: 1.45;
      margin: 0;
      padding: 16px;
      background: #ffffff;
    }
    .header {
      display: flex;
      justify-content: space-between;
      align-items: flex-start;
      border-bottom: 2px solid #111827;
      padding-bottom: 14px;
      margin-bottom: 18px;
      gap: 16px;
    }
    .brand { display: flex; gap: 12px; align-items: center; }
    .logo { max-width: 72px; max-height: 72px; object-fit: contain; }
    .company-name { font-size: 20px; font-weight: 700; margin: 0; color: #111827; }
    .muted { color: #6b7280; font-size: 11px; }
    .doc-meta { text-align: right; white-space: nowrap; }
    .doc-title { font-size: 22px; font-weight: 700; letter-spacing: 0.06em; margin: 0; color: #1d4ed8; }
    .grid {
      display: flex;
      justify-content: space-between;
      gap: 20px;
      margin-bottom: 18px;
      padding: 12px;
      background: #f9fafb;
      border: 1px solid #e5e7eb;
      border-radius: 6px;
    }
    .label { font-size: 10px; text-transform: uppercase; letter-spacing: 0.05em; color: #6b7280; font-weight: 600; margin-bottom: 4px; }
    table { width: 100%; border-collapse: collapse; margin-bottom: 18px; }
    th {
      background: #111827;
      color: #ffffff;
      font-size: 11px;
      text-transform: uppercase;
      letter-spacing: 0.03em;
      padding: 8px 10px;
      text-align: left;
    }
    td { padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top; }
    .num { text-align: right; white-space: nowrap; }
    .center { text-align: center; white-space: nowrap; }
    .strong { font-weight: 600; }
    .summary-wrap { display: flex; justify-content: space-between; gap: 24px; }
    .notes { flex: 1; font-size: 11px; }
    .totals { width: 270px; border-collapse: collapse; }
    .totals td { border-bottom: 1px solid #e5e7eb; padding: 6px 8px; }
    .totals tr.grand td { background: #eff6ff; font-weight: 700; font-size: 13px; color: #111827; border-top: 2px solid #1d4ed8; border-bottom: 2px solid #1d4ed8; }
    .totals tr.balance td { font-weight: 700; font-size: 13px; color: #1d4ed8; }
    .terms { margin-top: 22px; padding-top: 12px; border-top: 1px solid #e5e7eb; font-size: 11px; }
    .signatures { display: flex; justify-content: space-between; margin-top: 40px; }
    .sig-box { width: 42%; border-top: 1px solid #6b7280; padding-top: 6px; text-align: center; font-size: 11px; color: #4b5563; }
    .footer { margin-top: 24px; text-align: center; font-size: 11px; color: #6b7280; }
  </style>
</head>
<body>
  <div class="header">
    <div class="brand">
      ${settings.logoBase64 ? `<img class="logo" src="${settings.logoBase64}" alt="Logo" />` : ''}
      <div>
        <h1 class="company-name">${escapeHtml(settings.companyName)}</h1>
        ${settings.tagline ? `<div class="muted">${escapeHtml(settings.tagline)}</div>` : ''}
        <div class="muted">${nl2br(settings.address)}</div>
        <div class="muted">
          ${escapeHtml(settings.phone)}${settings.email ? ` &bull; ${escapeHtml(settings.email)}` : ''}
        </div>
        ${settings.regNumber ? `<div class="muted">Reg: ${escapeHtml(settings.regNumber)}</div>` : ''}
      </div>
    </div>
    <div class="doc-meta">
      <h2 class="doc-title">QUOTATION</h2>
      <div><strong>No:</strong> ${escapeHtml(bill.quoteNumber)}</div>
      <div><strong>Issued:</strong> ${issueDate}</div>
      <div><strong>Status:</strong> ${escapeHtml(bill.status.toUpperCase())}</div>
    </div>
  </div>

  <div class="grid">
    <div>
      <div class="label">Quotation For</div>
      <div><strong>${escapeHtml(bill.customer.name)}</strong></div>
      ${bill.customer.phone ? `<div>${escapeHtml(bill.customer.phone)}</div>` : ''}
      ${bill.customer.address ? `<div class="muted">${nl2br(bill.customer.address)}</div>` : ''}
    </div>
    <div style="text-align:right;">
      <div class="label">Event Details</div>
      <div><strong>Event Date:</strong> ${escapeHtml(bill.eventDate || 'TBD')}</div>
      <div><strong>Return Date:</strong> ${escapeHtml(bill.returnDate || 'TBD')}</div>
      <div><strong>Duration:</strong> ${bill.rentalDays} day${bill.rentalDays === 1 ? '' : 's'}</div>
    </div>
  </div>

  <table>
    <thead>
      <tr>
        <th style="width:36px;text-align:right;">#</th>
        <th>Item &amp; Details</th>
        <th style="width:60px;text-align:right;">Qty</th>
        <th style="width:82px;text-align:center;">Billing</th>
        <th style="width:105px;text-align:right;">Rate</th>
        <th style="width:115px;text-align:right;">Amount</th>
      </tr>
    </thead>
    <tbody>${rowsHtml}</tbody>
  </table>

  <div class="summary-wrap">
    <div class="notes">
      ${bill.notes ? `<div class="label">Notes / Setup Instructions</div><p>${nl2br(bill.notes)}</p>` : ''}
    </div>
    <table class="totals">
      <tr><td>Subtotal</td><td class="num">${fmt(totals.subtotal)}</td></tr>
      ${totals.discountAmount > 0 ? `<tr><td>Discount</td><td class="num">- ${fmt(totals.discountAmount)}</td></tr>` : ''}
      ${bill.deliveryFee > 0 ? `<tr><td>Delivery / Setup</td><td class="num">${fmt(bill.deliveryFee)}</td></tr>` : ''}
      <tr class="grand"><td>Rental Total</td><td class="num">${fmt(totals.rentalTotal)}</td></tr>
      ${bill.securityDeposit > 0 ? `<tr><td>Refundable Deposit</td><td class="num">${fmt(bill.securityDeposit)}</td></tr>` : ''}
      ${bill.advancePaid > 0 ? `<tr><td>Advance Paid</td><td class="num">- ${fmt(bill.advancePaid)}</td></tr>` : ''}
      <tr class="balance"><td>Balance Due</td><td class="num">${fmt(totals.balanceDue)}</td></tr>
    </table>
  </div>

  ${settings.quotationTerms ? `<div class="terms"><div class="label">Terms &amp; Conditions</div><div>${nl2br(settings.quotationTerms)}</div></div>` : ''}

  <div class="signatures">
    <div class="sig-box">Authorized Signature<br />(${escapeHtml(settings.companyName)})</div>
    <div class="sig-box">Customer Acceptance<br />(Signature &amp; Date)</div>
  </div>

  ${settings.footerNote ? `<div class="footer">${escapeHtml(settings.footerNote)}</div>` : ''}
</body>
</html>`;
}

export function buildWhatsAppSummaryText(bill: Bill, settings: StoreSettings): string {
  const fmt = (n: number) => formatMoney(n, settings.currency, settings.decimals);
  const totals = calcBillTotals(
    bill.lineItems,
    bill.discount,
    bill.deliveryFee,
    bill.securityDeposit,
    bill.advancePaid
  );

  const lines = bill.lineItems.map((line) => {
    const unitPart =
      line.pricingUnitSnapshot === 'day'
        ? `${line.quantity} x ${line.days}d`
        : line.pricingUnitSnapshot === 'event'
          ? `${line.quantity}x`
          : 'Flat';
    return `- ${line.nameSnapshot} (${unitPart}): ${fmt(calcLineTotal(line))}`;
  });

  const parts = [
    `*${settings.companyName}*`,
    `Quotation: *${bill.quoteNumber}*`,
    `Customer: ${bill.customer.name}`,
    `Event Date: ${bill.eventDate || 'TBD'} (${bill.rentalDays} day${bill.rentalDays === 1 ? '' : 's'})`,
    '',
    '*Items:*',
    ...lines,
    '',
  ];

  if (totals.discountAmount > 0) parts.push(`Discount: - ${fmt(totals.discountAmount)}`);
  if (bill.deliveryFee > 0) parts.push(`Delivery / Setup: ${fmt(bill.deliveryFee)}`);
  parts.push(`*Rental Total: ${fmt(totals.rentalTotal)}*`);
  if (bill.securityDeposit > 0) parts.push(`Refundable Deposit: ${fmt(bill.securityDeposit)}`);
  if (bill.advancePaid > 0) parts.push(`Advance Paid: - ${fmt(bill.advancePaid)}`);
  parts.push(`*Balance Due: ${fmt(totals.balanceDue)}*`);

  if (settings.phone) {
    parts.push('', `Contact: ${settings.phone}`);
  }

  return parts.join('\n');
}
EXPO_FILE_EOF

cat <<'EXPO_FILE_EOF' > utils/sampleData.ts
import { PricingUnit } from '@/types/models';

export interface SampleItemSeed {
  name: string;
  category: string;
  unitPrice: number;
  pricingUnit: PricingUnit;
  details: string;
  stockQty?: number;
}

export const SAMPLE_RENTAL_ITEMS: SampleItemSeed[] = [
  {
    name: 'Banquet Chair (White)',
    category: 'Seating',
    unitPrice: 250,
    pricingUnit: 'day',
    details: 'Stackable chair with white cover option',
    stockQty: 250,
  },
  {
    name: 'Plastic Armchair',
    category: 'Seating',
    unitPrice: 120,
    pricingUnit: 'day',
    details: 'Standard indoor/outdoor event chair',
    stockQty: 300,
  },
  {
    name: 'Round Banquet Table (6 ft)',
    category: 'Tables',
    unitPrice: 1800,
    pricingUnit: 'day',
    details: 'Seats 8–10 guests; linen charged separately',
    stockQty: 30,
  },
  {
    name: 'Buffet Table (Rectangular)',
    category: 'Tables',
    unitPrice: 1200,
    pricingUnit: 'day',
    details: '6×2.5 ft folding serving table',
    stockQty: 25,
  },
  {
    name: 'Marquee Canopy Tent (20×20 ft)',
    category: 'Tents',
    unitPrice: 18000,
    pricingUnit: 'event',
    details: 'Waterproof canopy with steel frame & installation',
    stockQty: 6,
  },
  {
    name: 'Warm Fairy Light String (10m)',
    category: 'Lighting',
    unitPrice: 650,
    pricingUnit: 'day',
    details: 'Warm white LED waterproof string',
    stockQty: 40,
  },
  {
    name: 'Portable PA Sound System',
    category: 'Sound',
    unitPrice: 12500,
    pricingUnit: 'event',
    details: '2 active speakers, mixer, and 2 wireless mics',
    stockQty: 4,
  },
  {
    name: 'Chafing Dish Set (Stainless)',
    category: 'Catering',
    unitPrice: 1100,
    pricingUnit: 'day',
    details: 'Includes pan, lid, frame, and fuel holder',
    stockQty: 20,
  },
];
EXPO_FILE_EOF

echo "✅ Created $(find . -type f | wc -l) files in $(pwd)"
echo ""
echo "Next steps:"
echo "  npm install && npx expo install --fix"
echo "  npx expo start --web"
echo "  npx eas-cli login && npx eas-cli build -p android --profile preview"
