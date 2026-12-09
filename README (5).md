# Salone Market

Shop local. Shop trusted.

Salone Market is a mobile marketplace that connects customers in Freetown, Sierra Leone, with trusted local sellers.

*TECH307 Mobile Commerce Systems Final Group Project*
*Limkokwing University of Creative Technology, Sierra Leone*
*Lecturer: Mr Augustine F. Ngobie | December 2026*

---

## 1. Team Members

| Name | Student ID | Role 
|---|---|---|
| [Name] | [ID] | [Role] |
| [Name] | [ID] | [Role] |
| [Name] | [ID] | [Role] |
| [Name] | [ID] | [Role] |
| [Name] | [ID] | [Role] |

## 2. About the Project

Many small businesses in Freetown sell only through market stalls and WhatsApp. Customers find it hard to search for products, compare prices or know which sellers to trust. Salone Market solves this with one simple app where every seller is checked and approved.

## 3. Main Features

| User | What they can do |
|---|---|
| Customer | Sign up, browse and search products, add to cart, pay, get a receipt, view orders, leave reviews |
| Seller | Add products with photos, set prices and stock, manage orders |
| Admin | Approve sellers, manage orders, view statistics |

## 4. Tools Used

| Part | Tool |
|---|---|
| Mobile app | FlutterFlow |
| Login, database and storage | Supabase |
| Payment | PayPal sandbox (test mode) and cash on delivery |

## 5. Repository Contents

| File | Description |
|---|---|
| `README.md` | Project overview (this page) |
| `salone_market_supabase_schema.sql` | Database tables, security rules and checkout |
| `salone_market_roles_update.sql` | Admin, seller and customer roles |
| `Salone_Market_Final_Project_Report.docx` | Full project report |
| `Salone_Market_Presentation.pptx` | Presentation slides |
| `screenshots/` | Pictures of the app and Supabase as proof of testing |

## 6. How to Run the Backend

1. Create a free project at [supabase.com](https://supabase.com).
2. Open **SQL Editor**, paste `salone_market_supabase_schema.sql` and click **Run**.
3. Do the same with `salone_market_roles_update.sql`.
4. Connect FlutterFlow to Supabase using the Project URL and the public (anon) key.

## 7. Security

- Each user can only see their own data (Row Level Security).
- Only admins can approve sellers or change user roles.
- No passwords, secret keys or card numbers are stored in this repository.

## 8. Future Plans

- Orange Money and Afrimoney payments
- Live delivery tracking
- Release on Google Play Store
