# Приложение В. Исходный код приложения

Основные модули настольного приложения «Парикмахерская» на C# и WPF.

## В.1 Запуск и авторизация

- [HairSalonIS.csproj](../../HairSalonIS.csproj) — целевая платформа и зависимости проекта.
- [App.xaml](../../App.xaml) — ресурсы WPF и точка входа интерфейса.
- [LoginWindow.xaml.cs](../../LoginWindow.xaml.cs) — проверка заполнения формы и открытие главного окна.
- [AuthService.cs](../../AuthService.cs) — запрос учётной записи и получение роли пользователя.

## В.2 Доступ к данным и главное окно

- [Database.cs](../../Database.cs) — подключение и выполнение запросов через Npgsql.
- [MainWindow.xaml.cs](../../MainWindow.xaml.cs) — навигация, выборки, сохранение данных и проверки прав.

## В.3 Формы заказов, расписания и поставок

- [OrderWindow.xaml.cs](../../OrderWindow.xaml.cs) — выбор клиента, мастера, услуг и материалов.
- [OrderDetailsWindow.xaml.cs](../../OrderDetailsWindow.xaml.cs) — просмотр и изменение списка услуг и материалов.
- [ScheduleWindow.xaml.cs](../../ScheduleWindow.xaml.cs) — поля даты и времени записи.
- [ShipmentWindow.xaml.cs](../../ShipmentWindow.xaml.cs) — выбор поставщика и материала, ввод количества.

## В.4 Архив, журнал и отчёты

- [OrderArchiveWindow.xaml.cs](../../OrderArchiveWindow.xaml.cs) — просмотр архивных записей.
- [ActionLogWindow.xaml.cs](../../ActionLogWindow.xaml.cs) — просмотр и поиск событий.
- [ReportsWindow.xaml.cs](../../ReportsWindow.xaml.cs) — формирование отчёта, выгрузка в PDF и XLSX.

## В.5 Получение услуг выбранного заказа

[OrderDetailsWindow.xaml.cs](../../OrderDetailsWindow.xaml.cs)

```csharp
private void LoadOrderServices()
{
    DataTable table = Database.ExecuteQuery(
        @"select
            s.name_service as ""Название услуги"",
            s.cost_service as ""Стоимость"",
            s.kategory_service as ""Категория""
          from Includes i
          join Service s on i.name_service = s.name_service
          where i.id_order = @orderId
          order by s.name_service",
        new NpgsqlParameter("@orderId", orderId)
    );
    ServicesDataGrid.ItemsSource = table.DefaultView;
}
```

## В.6 Проверка времени и состава заказа

[OrderWindow.xaml.cs](../../OrderWindow.xaml.cs)

```csharp
if (timeBefore <= timeFrom)
{
    MessageBox.Show("Время окончания должно быть позже времени начала.", "Проверка данных", MessageBoxButton.OK, MessageBoxImage.Warning);
    return;
}
if (SelectedServices.Count == 0)
{
    MessageBox.Show("Добавьте хотя бы одну услугу в заказ.", "Проверка данных", MessageBoxButton.OK, MessageBoxImage.Warning);
    return;
}
```

## В.7 Расчёт итогов отчёта

[ReportsWindow.xaml.cs](../../ReportsWindow.xaml.cs)

```csharp
int ordersCount = currentReportTable.Rows.Count;
decimal servicesSum = 0;
decimal chequeSum = 0;
foreach (DataRow row in currentReportTable.Rows)
{
    if (row["Сумма услуг"] != DBNull.Value)
    {
        servicesSum += Convert.ToDecimal(row["Сумма услуг"]);
    }
    if (row["Сумма чека"] != DBNull.Value)
    {
        chequeSum += Convert.ToDecimal(row["Сумма чека"]);
    }
}
```

## В.8 Загрузка данных в главное окно

[MainWindow.xaml.cs](../../MainWindow.xaml.cs)

```csharp
private void LoadData(string title, string query, string tableName)
{
    PageTitleTextBlock.Text = title;
    currentTable = tableName;
    DataTable table = Database.ExecuteQuery(query);
    MainDataGrid.ItemsSource = table.DefaultView;
}
```
