"""Which recorded screen goes where: a file per session of #831, a row per
line of its list. `None` as the title takes the recording's own name."""

SESSIONS = {
    "01 Kit and sidebar": [
        ("Kit", ["@kit"]),
        ("5. Sidebar", ["ledger", ("budget_switcher_open", "Budget switcher open"), ("account_right_click", "5a. Right-click on an account")]),
        ("29. Toasts", [("confirm_early", "Saved, with Undo"), ("row_just_added", "A row just added"), ("two_combined", "From another computer"), ("failure_popup", "29a. Something failed")]),
    ],
    "02 Ledger rows and entry": [
        ("9. Register", ["ledger", ("ledger_tabs_four", "Four tabs"), ("row_actions", "Right-click menu"), ("row_category_list", "A row's Category list"), ("move_to", "Move to"), ("looks_paid", "Did this pay the bill?"), ("overdue_row", "Overdue"), ("stale_rows", "Old uncleared rows"), ("split_card", "A split's card"), ("ledger_smallest_window", "Smallest window")]),
        ("10. Entry row", [("entry_open", "New"), ("edit_row", "Edit"), ("entry_needs", "What's missing"), ("date_picker", "Date"), ("entry_new_category", "Category list, new category"), ("entry_transfer", "Transfer"), ("entry_exchange", "Another currency"), ("split_at_top", "Split"), ("split_pays_two", "A split that pays two"), ("change_locked_amount", "Changing a reconciled row")]),
        ("10a. All accounts", [("all_accounts", "All accounts"), ("all_accounts_category", "One category's rows"), ("all_accounts_entry", "Entering a row")]),
        ("10b. Account with no rows", ["account_start"]),
        ("10c. The bill question", [("bill_question_part", "Part of it"), ("confirm_open", "Confirm"), ("confirm_early", "Confirm early"), ("confirm_short", "Confirm, less than due")]),
    ],
    "03 Ledger header and forecast": [
        ("6. Header and forecast", [("ledger", "Two paychecks"), ("ledger_card", "A credit card"), ("forecast_span_90", "90 days"), ("forecast_under_water", "Runs out")]),
        ("6. The Forecast page", [("forecast_page", "Before each payday"), ("forecast_page_short", "Runs out"), ("forecast_page_warn", "Warn under"), ("forecast_late_income", "Late income")]),
        ("6. Its popups", [("forecast_card", "Pointing at a day"), ("forecast_bills", "The bills before its end"), ("forecast_span_custom", "Custom…"), ("forecast_worst_case", "Day-to-day, worst case"), ("forecast_budgeted_card", "Day-to-day before a date"), ("forecast_zoom_pick", "Dragging to zoom"), ("forecast_zoomed", "Zoomed")]),
        ("7. Reconcile", ["reconcile"]),
        ("8. Count", ["count_cash"]),
    ],
    "04 Budget page": [
        ("11. The sum", [("budget_plans", "Budget"), ("budget_step_band", "With the Savings step"), ("budget_step_band_debt", "Savings step, a debt"), ("walk_bills", "First steps"), ("budget_assign_over", "Assigned too much"), ("budget_currencies", "Two currencies")]),
        ("12. Category rows", [("budget_ready", "Ready"), ("budget_envelopes", "Set amounts"), ("budget_from_column", "Left from last month"), ("budget_not_paid_yet", "Not paid yet"), ("budget_bill_skipped", "A skipped payment"), ("budget_two_earners", "Two earners"), ("budget_goal_after_date", "A goal after its date"), ("budget_goal_still_expected", "A goal still expected"), ("category_right_click", "12a. Right-click on a category")]),
        ("14. Move money", [("budget_move", "Move"), ("budget_move_here", "Into a category"), ("budget_move_here_open", "Into, the list open")]),
        ("17a. Income tab", [("budget_income", "Income"), ("budget_income_pay", "With a regular income"), ("pay_right_click", "Right-click menu")]),
    ],
    "05 Budget windows": [
        ("13. A category opened", [("budget_line_edit", "Edit"), ("budget_line_group", "Its group"), ("budget_plan_open", "Its plan"), ("budget_plan_twice", "Twice a month"), ("budget_accounts_open", "Paid from")]),
        ("15. New category", [("budget_categories", "New category"), ("budget_plan_custom", "Custom… repeat")]),
        ("16. Emoji chooser", ["emoji_list"]),
        ("17. Pay window", [("pay_setup", "Regular income"), ("pay_setup_split", "Split between accounts"), ("pay_stop_window", "Stop counting on it")]),
        ("24. Questions first", [("budget_delete", "Delete category"), ("category_merge", "Merge"), ("budget_clear_window", "Clear Assigned"), ("budget_goal_move", "Move a goal's money")]),
    ],
    "06 Savings and Payees": [
        ("18. Savings", ["savings", ("savings_payoff", "Step 2, the two ways"), ("goal_new", "New goal"), ("goal_new_errors", "New goal, what's missing"), ("goals_two", "Goals")]),
        ("19. Payees", ["payees", ("payees_edit", "A payee opened")]),
    ],
    "07 Reports and Settings": [
        ("20. Reports", [("spending", "Bars"), ("spending_pie", "Pie"), ("spending_time", "Over time"), ("spending_category", "One category"), ("spending_category_pie", "One category, pie")]),
        ("21. Settings", [("settings_budget", "Budget"), ("settings_colors", "Appearance"), ("settings_folder", "Your computers"), ("settings_folder_apart", "Your computers, apart"), ("settings_failing", "Backups failing"), ("backup_reminder", "Backup reminder"), ("settings_recent_problems", "Recent problems")]),
        ("25. Budgets", [("budget_new_window", "New budget"), ("budget_delete_window", "Delete budget")]),
    ],
    "08 Accounts, import, two computers": [
        ("22. Accounts", [("account_new", "Add account"), ("account_currency_list", "Its currency"), ("account_edit", "Edit account"), ("account_archive", "Archive"), ("account_delete", "Delete"), ("account_move_budget", "22a. Move to another budget"), ("delete_locked", "22b. Delete a reconciled row")]),
        ("23. Import", [("import_columns", "The file's columns"), ("import_before_opening", "Rows before the opening balance"), ("import_same_purchase", "The same purchase")]),
        ("26. Two computers", [("two_ledgers", "Changed on two computers"), ("two_rows", "26a. Choose one by one"), ("two_erased", "Erased on the other")]),
        ("27. A folder", [("folder_has_ledger", "Already has a ledger"), ("folder_cant_open", "Can't be opened")]),
        ("28. Restore and start over", [("restore_dialog", "Restore this backup?"), ("restore_keep_on_folder", "Restore, kept in a folder"), ("bring_ledger_here", "Bring this ledger here?"), ("new_ledger_dialog", "Erase everything"), ("erase_shared", "Erase, shared")]),
    ],
    "09 First-time startup": [
        ("1. Start", [("start_choice", "How do you want to start?"), ("start_restore", "1a. Restore from backup"), ("start_choice_open", "1b. Open ledger"), ("start_open_no_ledger", "1b. No ledger in the folder")]),
        ("2. Your recovery key", [("recovery_key_setup", "The key"), ("recovery_key_not_kept", "2a. Not saved yet")]),
        ("3. Enter your recovery key", [("start_enter_key", "The key"), ("start_key_wrong", "Wrong key"), ("check_key", "3a. Check your key"), ("backup_key", "3a. A backup's own key"), ("start_new_ledger_ask", "3b. Start a new ledger?"), ("where_is_your_ledger", "3c. Where is your ledger?")]),
        ("4. Setup", [("setup_first_launch", "First launch"), ("setup_accounts", "4a. Accounts"), ("setup_adding", "4a. Adding one"), ("setup_pay", "4b. Pay"), ("setup_pay_none", "4b. No regular pay"), ("setup_pay_saved", "4b. Pay saved"), ("setup_money", "4c. Money you have"), ("walk_bills", "4d. First steps on Budget")]),
        ("4e. When startup fails", [("startup_failed", "Couldn't open"), ("startup_failed_details", "With details"), ("start_couldnt_read_key", "Couldn't read the key"), ("start_couldnt_keep_key", "Couldn't keep the key"), ("start_newer", "Saved by a newer version")]),
    ],
    "10 Phone Ledger and adding": [
        ("32. Ledger tab", [("phone_register_bank", "Ledger"), ("phone_account_pick", "Accounts list"), ("phone_account", "Account card"), ("phone_paid_ask_line", "Did this pay the bill?"), ("phone_account_menu", "Account's ⋯"), ("phone_register_behind", "Behind the computer"), ("phone_row_edit", "32a. A row opened"), ("phone_row_menu", "32a. Its ⋯"), ("phone_row_move_to", "32a. Move to")]),
        ("32b. Forecast", [("phone_forecast_parts", "Forecast"), ("phone_forecast_zoomed", "Zoomed"), ("phone_worst_case", "Worst case"), ("phone_warn_under", "Warn under")]),
        ("33. Reconcile", ["phone_reconcile", ("phone_reconcile_adjust_ask", "33a. Doesn't match")]),
        ("34. Add a transaction", [("phone_ledger", "Amount pad"), ("phone_pad_sum", "A sum"), ("phone_money_in", "Money in"), ("phone_category", "Category list"), ("phone_transfer", "Transfer"), ("phone_transfer_list", "Transfer, the list"), ("phone_split", "34a. Split"), ("phone_split_return", "34a. A return"), ("phone_memo", "34c. Memo"), ("phone_short", "A short phone")]),
        ("35. Count", ["phone_count"]),
        ("48. Messages", [("phone_saved", "Saved")]),
    ],
    "11 Phone Budget": [
        ("36. Budget tab", [("phone_budget", "Budget"), ("phone_budget_sum", "The sum"), ("phone_budget_step", "Savings step"), ("phone_walk", "First steps"), ("phone_budget_sections", "Sections"), ("phone_budget_groups", "Groups"), ("phone_budget_ready", "Ready"), ("phone_budget_goal_after_date", "A goal after its date"), ("phone_budget_goal_still_expected", "A goal still expected")]),
        ("36a. Sheets", [("phone_move_sheet", "Move money"), ("phone_goal_move", "36d. Move what's left"), ("phone_budget_switcher", "36e. Budgets"), ("phone_budget_delete", "36e. Delete budget"), ("phone_archived_categories", "36b. Archived categories")]),
        ("36c. Income", [("phone_income", "Income"), ("phone_pay", "Regular income"), ("phone_pay_stop_ask", "36f. Stop counting on it"), ("phone_pay_leave_ask", "36f. Leaving, not saved")]),
        ("37. New category", [("phone_new_category_types", "The four types"), ("phone_new_category", "A payment"), ("phone_repeat_list", "How often"), ("phone_custom_repeat", "Custom…"), ("phone_emoji", "Emoji"), ("phone_new_group", "37a. New group"), ("phone_delete_money", "37a. Delete category"), ("phone_category_name_taken", "37b. Name taken")]),
    ],
    "12 Phone Savings, Accounts, Payees": [
        ("38. Savings tab", [("phone_savings", "Steps"), ("phone_savings_debt", "Debts"), ("phone_savings_goals", "Goals"), ("phone_savings_compare", "Compare the two ways")]),
        ("39. Accounts", [("phone_accounts_archived", "Accounts"), ("phone_new_account", "39a. Add account"), ("phone_edit_account", "39a. Edit account"), ("phone_account_move", "39b. Move to another budget"), ("phone_account_archive", "39b. Archive"), ("phone_account_delete", "39b. Delete")]),
        ("40. Payees", ["phone_payees", ("phone_payee_card", "A payee")]),
        ("41. Spending", [("phone_spending", "Bars"), ("phone_spending_pie", "Pie"), ("phone_spending_time", "Over time"), ("phone_spending_category", "One category"), ("phone_spending_category_pie", "One category, pie")]),
        ("45. Import", [("phone_import_which_account", "Which account?"), ("phone_import", "The columns"), ("phone_import_new_account", "Into a new account")]),
    ],
    "13 Phone startup, Settings, sharing": [
        ("30. Start", [("phone_start", "How do you want to start?"), ("phone_start_open", "Open ledger"), ("phone_new_key", "30a. The recovery key"), ("phone_restore_problem", "30b. Restore from backup"), ("phone_enter_key", "30c. Enter your key"), ("phone_where_ledger", "30c. Where is your ledger?")]),
        ("30d. When startup fails", [("phone_no_ledger", "No ledger there"), ("phone_wrong_key", "Wrong key"), ("phone_cant_read_folder", "Can't read the folder"), ("phone_newer", "Saved by a newer version"), ("phone_own_wont_open", "This phone's own")]),
        ("31. Setup", [("phone_setup_accounts", "31a. Accounts"), ("phone_setup_money", "31c. Money you have"), ("phone_walk", "31d. First steps")]),
        ("42. Backups", ["phone_backups", ("phone_restore_ask", "42a. Restore this backup?")]),
        ("43. Another phone or computer", [("phone_share", "Share"), ("phone_share_moved", "Moved"), ("phone_share_has_ledger", "43a. Already holds a ledger"), ("phone_share_move_back", "43a. Move back?")]),
        ("44. Settings", [("phone_settings", "Settings"), ("phone_settings_end", "Its end"), ("phone_check_key", "Check my key"), ("phone_new_budget", "New budget"), ("phone_recent_problems", "Recent problems"), ("phone_erase_ask", "44a. Erase everything")]),
        ("46. Changed in two places", [("phone_asking", "Choose"), ("phone_apart", "Can't be put together")]),
        ("47. Not on your computer yet", [("phone_waiting", "Waiting"), ("phone_waiting_open_ask", "47a. Open this entry?")]),
    ],
}

# The Kit's pieces, cut out of recorded screens: a title, then the recording
# and the widget (or key) each piece is, and which of them when not the first few.
KIT = [
    ("Buttons", [("ledger", "_PrimaryButton"), ("ledger", "BarButton"), ("entry_open", "_AddButton")]),
    ("Chips", [("ledger", "CategoryChip"), ("ledger", "_KeyChip"), ("ledger", "_SpanChoice"), ("ledger", "_Tab")]),
    ("Sidebar pieces", [("ledger", "_BudgetSwitcher"), ("ledger", "_AccountTile"), ("ledger", "Wordmark")]),
    ("Fields", [("entry_open", "_Field"), ("entry_open", "DateField"), ("entry_open", "MoneyWaySwitch"), ("ledger", "_SearchField")]),
    ("Lists", [("payee_list", "_Autocomplete", [0]), ("category_list", "_Autocomplete", [1]), ("row_category_list", "CategoryMenu", [3])]),
    ("Calendar", [("date_picker", "Calendar")]),
    ("Rows", [("ledger", "_PostedRow"), ("ledger", "_ScheduledRow"), ("budget_plans", "_CategoryRow")]),
    ("Bars and rings", [("used_bar", "UsedBar", [0, 1, 4, 5])]),
    ("Type cards", [("budget_categories", "_TypeCard")]),
    ("Toasts", [("confirm_early", "_Toast"), ("two_combined", "_Toast"), ("failure_popup", "_Toast")]),
]
