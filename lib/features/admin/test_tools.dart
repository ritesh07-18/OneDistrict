/// TEMPORARY testing switch — NOT for production once testing is finished.
///
/// While Razorpay test payments are being exercised, this enables an admin-only
/// "Testing tools" card (see `widgets/admin_test_tools_card.dart`) that clears
/// grocery order history so test orders don't pile up.
///
/// REMOVAL CHECKLIST when testing is done:
///   1. Set [kGroceryTestToolsEnabled] to `false` (the card disappears).
///   2. Delete this file and `widgets/admin_test_tools_card.dart`.
///   3. Remove the one-line reference in `admin_settlement_screen.dart`.
///   4. Drop the RPC: `DROP FUNCTION IF EXISTS public.admin_clear_grocery_order_history(text, boolean);`
///   5. Optionally remove `clearGroceryOrderHistory` from `grocery_service.dart`.
const bool kGroceryTestToolsEnabled = true;
