@IsTest
private class EmployeeControllerTest {

    @TestSetup
    static void createTestData() {
        Employee__c employee = new Employee__c(
            Employee_Name__c = 'John Smith',
            Employee_Email__c = 'john.smith@test.com',
            Employee_Code__c = 'EMP001',
            Department__c = 'Engineering',
            Job_Title__c = 'Software Engineer',
            Joining_Date__c = Date.newInstance(2026, 1, 15),
            Status__c = 'Active'
        );

        insert employee;
    }

    private static User createStandardUser() {
        Profile profile = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Standard User'
            LIMIT 1
        ];

        String uniqueValue =
            String.valueOf(DateTime.now().getTime()) +
            String.valueOf(Crypto.getRandomInteger());

        User testUser = new User(
            Alias = 'empstd',
            Email = 'empstd' + uniqueValue + '@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Standard User',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = profile.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            Username = 'empstd' + uniqueValue + '@test.com'
        );

        insert testUser;
        return testUser;
    }

    private static User createHRUser() {
        User hrUser = createStandardUser();

        PermissionSet hrPermissionSet = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'ELT_HR_Permission_Set'
            LIMIT 1
        ];

        insert new PermissionSetAssignment(
            AssigneeId = hrUser.Id,
            PermissionSetId = hrPermissionSet.Id
        );

        return hrUser;
    }

    @IsTest
    static void getEmployees_returnsEmployees() {
        User hrUser = createHRUser();

        System.runAs(hrUser) {
            Test.startTest();

            List<Employee__c> employees =
                EmployeeController.getEmployees();

            Test.stopTest();

            System.assertEquals(
                1,
                employees.size(),
                'One employee should be returned.'
            );

            System.assertEquals(
                'John Smith',
                employees[0].Employee_Name__c,
                'The expected employee should be returned.'
            );
        }
    }

@IsTest
static void createEmployee_requiresPermission() {
    User unauthorizedUser = createStandardUser();

    System.runAs(unauthorizedUser) {
        Employee__c employee = new Employee__c(
            Employee_Name__c = 'Sarah Johnson',
            Employee_Email__c = 'sarah.johnson@test.com',
            Employee_Code__c = 'EMP002',
            Department__c = 'Sales',
            Job_Title__c = 'Sales Manager',
            Joining_Date__c = Date.newInstance(2026, 2, 1),
            Status__c = 'Active'
        );

        Test.startTest();

        try {
            EmployeeController.createEmployee(employee);

            System.assert(
                false,
                'Unauthorized users should not be allowed to create employees.'
            );
        } catch (AuraHandledException e) {
            System.assertEquals(
                'You are not authorized to manage employees.',
                e.getMessage(),
                'Unauthorized users should receive the expected authorization error.'
            );
        }

        Test.stopTest();
    }
}

@IsTest
static void createEmployee_createsEmployeeForHR() {
    User hrUser = createHRUser();

    System.runAs(hrUser) {
        Employee__c employee = new Employee__c(
            Employee_Name__c = 'Sarah Johnson',
            Employee_Email__c = 'sarah.johnson@test.com',
            Employee_Code__c = 'EMP002',
            Department__c = 'Sales',
            Job_Title__c = 'Sales Manager',
            Joining_Date__c = Date.newInstance(2026, 2, 1),
            Status__c = 'Active',
            Manager__c = hrUser.Id
        );

        Test.startTest();

        Employee__c created =
            EmployeeController.createEmployee(employee);

        Test.stopTest();

        System.assertNotEquals(
            null,
            created.Id,
            'HR user should be able to create an employee.'
        );
    }
}

@IsTest
static void updateEmployee_updatesEmployee() {
    User hrUser = createHRUser();

    Employee__c employee = [
        SELECT
            Id,
            Employee_Name__c,
            Employee_Email__c,
            Employee_Code__c,
            Department__c,
            Job_Title__c,
            Joining_Date__c,
            Status__c,
            Manager__c
        FROM Employee__c
        LIMIT 1
    ];

    employee.Job_Title__c = 'Senior Software Engineer';
    employee.Manager__c = hrUser.Id;

    System.runAs(hrUser) {
        Test.startTest();

        Employee__c updatedEmployee =
            EmployeeController.updateEmployee(employee);

        Test.stopTest();

        System.assertEquals(
            'Senior Software Engineer',
            updatedEmployee.Job_Title__c,
            'Job title should be updated.'
        );
    }
}

@IsTest
static void updateEmployee_preventsDuplicateEmployeeCode() {
    User hrUser = createHRUser();

    Employee__c firstEmployee = [
        SELECT
            Id,
            Employee_Name__c,
            Employee_Email__c,
            Employee_Code__c,
            Department__c,
            Job_Title__c,
            Joining_Date__c,
            Status__c
        FROM Employee__c
        LIMIT 1
    ];

    Employee__c secondEmployee = new Employee__c(
        Employee_Name__c = 'Sarah Johnson',
        Employee_Email__c = 'sarah.johnson@test.com',
        Employee_Code__c = 'EMP002',
        Department__c = 'Sales',
        Job_Title__c = 'Sales Executive',
        Joining_Date__c = Date.newInstance(2026, 2, 1),
        Status__c = 'Active'
    );

    firstEmployee.Employee_Code__c = 'EMP002';

    System.runAs(hrUser) {
        insert secondEmployee;

        Test.startTest();

        try {
            EmployeeController.updateEmployee(firstEmployee);

            System.assert(
                false,
                'Expected duplicate employee code failure.'
            );
        } catch (AuraHandledException e) {
            System.assert(
                e.getMessage().contains(
                    'Employee code already exists'
                ),
                'Expected duplicate employee code error.'
            );
        }

        Test.stopTest();
    }
}

@IsTest
static void searchEmployees_filtersBySearchTerm() {
    User hrUser = createHRUser();

    System.runAs(hrUser) {
        Test.startTest();

        List<Employee__c> employees =
            EmployeeController.searchEmployees(
                'John',
                null,
                null
            );

        Test.stopTest();

        System.assertEquals(
            1,
            employees.size(),
            'John should be returned by the search.'
        );

        System.assertEquals(
            'John Smith',
            employees[0].Employee_Name__c,
            'The search should return John Smith.'
        );
    }
}

@IsTest
static void searchEmployees_filtersByDepartment() {
    User hrUser = createHRUser();

    System.runAs(hrUser) {
        Test.startTest();

        List<Employee__c> employees =
            EmployeeController.searchEmployees(
                null,
                'Engineering',
                null
            );

        Test.stopTest();

        System.assertEquals(
            1,
            employees.size(),
            'Only Engineering employee should be returned.'
        );

        System.assertEquals(
            'Engineering',
            employees[0].Department__c
        );
    }
}

@IsTest
static void searchEmployees_filtersByStatus() {
    User hrUser = createHRUser();

    System.runAs(hrUser) {
        Test.startTest();

        List<Employee__c> employees =
            EmployeeController.searchEmployees(
                null,
                null,
                'Active'
            );

        Test.stopTest();

        System.assertEquals(
            1,
            employees.size(),
            'Only active employee should be returned.'
        );

        System.assertEquals(
            'Active',
            employees[0].Status__c
        );
    }
}

@IsTest
static void searchEmployees_supportsCombinedFilters() {
    User hrUser = createHRUser();

    System.runAs(hrUser) {
        Test.startTest();

        List<Employee__c> employees =
            EmployeeController.searchEmployees(
                'John',
                'Engineering',
                'Active'
            );

        Test.stopTest();

        System.assertEquals(
            1,
            employees.size(),
            'The combined filters should return John.'
        );

        System.assertEquals(
            'John Smith',
            employees[0].Employee_Name__c
        );
    }
}

@IsTest
static void createEmployee_validatesRequiredFields() {
    User hrUser = createHRUser();

    System.runAs(hrUser) {
        Test.startTest();

        List<Employee__c> invalidEmployees = new List<Employee__c>{
            null,
            new Employee__c(),
            new Employee__c(Employee_Name__c = 'A'),
            new Employee__c(Employee_Name__c = 'A', Employee_Email__c = 'a@test.com'),
            new Employee__c(Employee_Name__c = 'A', Employee_Email__c = 'a@test.com', Employee_Code__c = 'C1'),
            new Employee__c(Employee_Name__c = 'A', Employee_Email__c = 'a@test.com', Employee_Code__c = 'C1', Department__c = 'Engineering'),
            new Employee__c(Employee_Name__c = 'A', Employee_Email__c = 'a@test.com', Employee_Code__c = 'C1', Department__c = 'Engineering', Job_Title__c = 'Dev'),
            new Employee__c(Employee_Name__c = 'A', Employee_Email__c = 'a@test.com', Employee_Code__c = 'C1', Department__c = 'Engineering', Job_Title__c = 'Dev', Joining_Date__c = Date.today())
        };

        for (Employee__c invalidEmployee : invalidEmployees) {
            try {
                EmployeeController.createEmployee(invalidEmployee);
                System.assert(false, 'Expected validation error.');
            } catch (AuraHandledException e) {
                System.assertNotEquals(null, e.getMessage());
            }
        }

        try {
            EmployeeController.updateEmployee(new Employee__c());
            System.assert(false, 'Expected Id required error.');
        } catch (AuraHandledException e) {
            System.assertEquals('Employee information is required.', e.getMessage());
        }

        Test.stopTest();
    }
}
}