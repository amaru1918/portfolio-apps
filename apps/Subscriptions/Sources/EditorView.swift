import SwiftData
import SwiftUI
import UIKit
import UserNotifications

struct SubscriptionEditor: View {
    let target: EditorTarget
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var name: String
    @State private var priceText: String
    @State private var currencyCode: String
    @State private var period: BillingPeriod
    @State private var nextBilling: Date
    @State private var colorIndex: Int
    @State private var isTrial: Bool
    @State private var trialEnd: Date
    @State private var remind: Bool
    @State private var reminderDays: Int
    @State private var permissionDenied = false
    @FocusState private var focusedField: Field?

    private enum Field {
        case name
        case price
    }

    init(target: EditorTarget) {
        self.target = target
        let today = Calendar.current.startOfDay(for: .now)
        switch target {
        case .new:
            _name = State(initialValue: "")
            _priceText = State(initialValue: "")
            _currencyCode = State(initialValue: CurrencyCatalog.defaultCode)
            _period = State(initialValue: .month)
            _nextBilling = State(initialValue: today)
            _colorIndex = State(initialValue: Int.random(in: 0..<Palette.hex.count))
            _isTrial = State(initialValue: false)
            _trialEnd = State(initialValue: Calendar.current.date(byAdding: .day, value: 7, to: today) ?? today)
            _remind = State(initialValue: false)
            _reminderDays = State(initialValue: 1)
        case .edit(let subscription):
            _name = State(initialValue: subscription.name)
            _priceText = State(initialValue: PriceInput.text(for: subscription.price))
            _currencyCode = State(initialValue: subscription.currencyCode)
            _period = State(initialValue: subscription.period)
            _nextBilling = State(initialValue: subscription.nextCharge())
            _colorIndex = State(initialValue: subscription.colorIndex)
            _isTrial = State(initialValue: subscription.isTrial)
            _trialEnd = State(initialValue: subscription.trialEnd ?? today)
            _remind = State(initialValue: subscription.reminderDays > 0)
            _reminderDays = State(initialValue: ReminderPlan.daysRange.contains(subscription.reminderDays) ? subscription.reminderDays : 1)
        }
    }

    private var isNew: Bool {
        if case .new = target { return true }
        return false
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var price: Decimal? {
        PriceInput.parse(priceText)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name, prompt: Text("For example, Cloud Storage"))
                        .textInputAutocapitalization(.words)
                        .focused($focusedField, equals: .name)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .price }
                    HStack {
                        TextField("Price", text: $priceText, prompt: Text(verbatim: PriceInput.text(for: 9.99)))
                            .keyboardType(.decimalPad)
                            .font(.money(.body))
                            .focused($focusedField, equals: .price)
                        Text(currencyCode)
                            .font(.money(.body))
                            .foregroundStyle(Color.softText)
                    }
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("Price"))
                    Picker("Currency", selection: $currencyCode) {
                        ForEach(CurrencyCatalog.codes(including: currencyCode), id: \.self) { code in
                            Text(CurrencyCatalog.name(code)).tag(code)
                        }
                    }
                    .pickerStyle(.navigationLink)
                } footer: {
                    if !priceText.isEmpty, price == nil {
                        Text("Type the price with digits, for example 9.99.")
                            .foregroundStyle(Color.tomato)
                    }
                }

                Section {
                    Picker("Billing period", selection: $period) {
                        ForEach(BillingPeriod.allCases) { period in
                            Text(period.title).tag(period)
                        }
                    }
                    .pickerStyle(.segmented)
                    DatePicker("Next payment", selection: $nextBilling, displayedComponents: .date)
                } header: {
                    Text("Paid Every")
                } footer: {
                    Text("Later payments are counted from this date.")
                }

                Section {
                    Toggle("Free trial", isOn: $isTrial.animation())
                    if isTrial {
                        DatePicker("Trial ends", selection: $trialEnd, displayedComponents: .date)
                    }
                } footer: {
                    if isTrial {
                        Text("The first payment is due when the trial ends.")
                    }
                }

                Section {
                    Toggle("Remind me", isOn: $remind.animation())
                    if remind {
                        Picker("Days before", selection: $reminderDays) {
                            ForEach(Array(ReminderPlan.daysRange), id: \.self) { days in
                                Text("\(days) days").tag(days)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                } header: {
                    Text("Reminder")
                } footer: {
                    if permissionDenied {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Notifications are turned off for this app. Turn them on in Settings to get reminders.")
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    openURL(url)
                                }
                            }
                            .font(.footnote.weight(.semibold))
                        }
                    } else {
                        Text("A notification comes at 10:00 before each payment and before the free trial ends.")
                    }
                }

                Section {
                    ColorChoice(selection: $colorIndex)
                } header: {
                    Text("Color")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle(isNew ? Text("New Subscription") : Text("Edit Subscription"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(trimmedName.isEmpty || price == nil)
                }
            }
            .onChange(of: isTrial) { _, trial in
                if trial { nextBilling = trialEnd }
            }
            .onChange(of: trialEnd) { _, end in
                if isTrial { nextBilling = end }
            }
            .onChange(of: remind) { _, on in
                if on { checkPermission() }
            }
        }
    }

    /// The system asks for permission only now, when a reminder is turned on.
    private func checkPermission() {
        guard !DemoScreen.isActive else { return }
        Task {
            switch await Reminders.authorizationStatus() {
            case .notDetermined:
                let granted = await Reminders.requestPermission()
                remind = granted
                permissionDenied = !granted
            case .denied:
                remind = false
                permissionDenied = true
            default:
                permissionDenied = false
            }
        }
    }

    private func save() {
        guard let price, !trimmedName.isEmpty else { return }
        let subscription: Subscription
        switch target {
        case .new:
            subscription = Subscription(
                name: trimmedName,
                price: price,
                currencyCode: currencyCode,
                period: period,
                nextBilling: nextBilling
            )
            context.insert(subscription)
        case .edit(let existing):
            subscription = existing
        }
        subscription.name = trimmedName
        subscription.price = price
        subscription.currencyCode = currencyCode
        subscription.period = period
        subscription.nextBilling = nextBilling
        subscription.colorIndex = colorIndex
        subscription.isTrial = isTrial
        subscription.trialEnd = isTrial ? trialEnd : nil
        subscription.reminderDays = remind ? reminderDays : 0
        try? context.save()
        Reminders.refresh(context)
        dismiss()
    }
}

struct ColorChoice: View {
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Palette.hex.indices, id: \.self) { index in
                Button {
                    selection = index
                } label: {
                    Circle()
                        .fill(Palette.color(index))
                        .frame(width: 30, height: 30)
                        .overlay {
                            if selection == index {
                                Image(systemName: "checkmark")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(3)
                        .overlay {
                            Circle()
                                .strokeBorder(selection == index ? Palette.color(index) : .clear, lineWidth: 2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(Palette.name(index)))
                .accessibilityAddTraits(selection == index ? .isSelected : [])
            }
        }
    }
}
