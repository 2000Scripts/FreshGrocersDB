if db_ID('KasiFreshGrocersDB') IS NOT NULL
    drop database KasiFreshGrocersDB;
GO

CREATE Database KasiFreshGrocersDB;
GO

USE KasiFreshGrocersDB;
GO

--tables 
--Suppliers
CREATE table Suppliers (
  SupplierID int primary key identity(1,1),
  SupplierName nvarchar(100) not null,
  ContactEmail nvarchar(100),
  Province nvarchar(50)
);
GO

--Branches
CREATE table Branches (
  BranchID int primary key identity(1,1),
  BranchName nvarchar(100) not null,
  Township nvarchar(100),
  Province nvarchar(50),
  ManagerName nvarchar(100) 
);
GO

--Products
CREATE table Products (
  ProductID int primary key identity(1,1),
  ProductName nvarchar(100) not null,
  Category nvarchar(100),
  UnitPrice decimal(10,2),
  SupplierID int foreign key references Suppliers(SupplierID)
);
GO

--Customers
CREATE table Customers (
  CustomerID int primary key identity(1,1),
  FirstName nvarchar(50),
  LastName nvarchar(50),
  Email nvarchar(100),
  phone nvarchar(20),
  LoyaltyTier nvarchar(20),
  SignupDate date,
);
GO

--Orders
CREATE table Orders (
  OrderID int primary key identity(1,1),
  CustomerID int foreign key references customers(customerID),
  BranchID int foreign key references Branches(BranchID),
  OrderDate Date,
  PaymentMethod nvarchar(50)
);
GO

--OrderItems
CREATE table OrderItems (
  OrderItemID int primary key identity(1,1),
  OrderID int foreign key references orders(OrderID),
  ProductID int foreign key references products(ProductID),
  Quantity int,
  UnitPrice decimal(10, 2)
);
GO

INSERT into Branches (BranchName, Township, Province, ManagerName)
values
('Kasi Fresh Grocer Soweto', 'Soweto', 'Gauteng', 'Thabiso Africa'),
('Kasi Fresh Grocer Alexandra', 'Alexandra', 'Gauteng', 'Lindiwe Dlamini'),
('Kasi Fresh Grocer Khayelitsha', 'Khayelitsha', 'Western Cape', 'Sifiso Ndlovu'),
('Kasi Fresh Grocer Umlazi', 'Umlazi', 'KwaZulu-Natal', 'Zanele Matlala'),
('Kasi Fresh Grocer Mamelodi', 'Mamelodi', 'Gauteng', 'Monica Mahlangu'),
('Kasi Fresh Grocer Mdantsane', 'Mdantsane', 'Eastern Cape', 'Ben Gcaba'),
('Kasi Fresh Grocer Tembisa', 'Tembisa', 'Gauteng', 'King Nkosi'),
('Kasi Fresh Grocer Galeshewe', 'Galeshewe', 'Northern Cape', 'Yaya Molefe')
GO

SELECT * from Branches;
GO

--queries
--total revenue per branch
SELECT b.BranchName, sum(oi.Quantity * oi.UnitPrice) as totalRevenue
from Orders o
JOIN Branches b on o.BranchID = b.BranchID
JOIN OrderItems oi on o.OrderID = oi.OrderID
GROUP BY b.BranchName
ORDER BY totalRevenue desc
GO

--unactive customers in the last 90 days 
SELECT c.CustomerID, c.FirstName, c.LastName
from Customers c
WHERE not exists (
    SELECT 1
    from Orders o
    WHERE o.CustomerID = c.CustomerID
      AND o.OrderDate >= dateAdd(DAY, -90, getDate())
);
GO

--index
CREATE nonclustered index IX_Orders_CustomerID on Orders(CustomerID);
GO

--trigger
if object_ID('trg_OrderItems_Insert', 'TR') IS NOT NULL
    drop trigger trg_OrderItems_Insert;
GO

CREATE trigger trg_OrderItems_Insert
on OrderItems
after insert
as
Begin
    if Exists (SELECT 1 from inserted WHERE Quantity < 0)
    Begin
        raiserror('Quantity cannot be negative', 16, 1);
        Rollback Transaction;
    End
end;
GO

--View
if object_ID('vw_SalesSummary', 'V') IS NOT NULL
    DROP VIEW vw_SalesSummary;
GO

CREATE view vw_SalesSummary as
SELECT c.FirstName + ' ' + c.LastName as CustomerName,
       p.ProductName,
       oi.Quantity,
       (oi.Quantity * oi.UnitPrice) as LineTotal
from Orders o
JOIN Customers c on o.CustomerID = c.CustomerID
JOIN OrderItems oi on o.OrderID = oi.OrderID
JOIN Products p on oi.ProductID = p.ProductID;
GO

--stored procedure
if object_ID('sp_UpdateLoyaltyPoints', 'P') IS NOT NULL
    DROP PROCEDURE sp_UpdateLoyaltyPoints;
GO

CREATE procedure sp_updatLoyaltyPoints
as
Begin
    set noAccount on;
    Begin try
        declare @CustomerID int, @TotalSpend decimal(10,2);
        declare cur cursor for
        SELECT CustomerID, sum(oi.Quantity * oi.UnitPrice) as TotalSpend
        from Orders o
        JOIN OrderItems oi on o.OrderID = oi.OrderID
        GROUP BY CustomerID;

        open cur;
        FETCH NEXT from cur into @CustomerID, @TotalSpend;

        WHILE @@fetch_status = 0
        Begin
            update Customers
            set LoyaltyTier = case
                when @TotalSpend > 5000 then 'Gold'
                when @TotalSpend > 2000 then 'Silver'
                else 'Bronze'
            End
            WHERE CustomerID = @CustomerID;

            FETCH NEXT from cur into @CustomerID, @TotalSpend;
        End

        close cur;
        deallocate cur;
    End try
    Begin catch
        print 'Error updating loyalty points: ' + error_message();
    End catch
End;
GO

--security(login procedure)
CREATE login ReportUser with Password = 'KasiFreshGrocers00login$';
GO
CREATE user ReportUser for login ReportUser;
GO
GRANT SELECT on vw_SalesSummary to ReportUser;
GO