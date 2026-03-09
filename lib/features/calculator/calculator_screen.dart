import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:spendwise/shared/theme/app_theme.dart';

// Currency formatter
final _currencyFormat = NumberFormat.currency(symbol: '₹', decimalDigits: 2);

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calculators'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.calculate), text: 'Calculator'),
            Tab(icon: Icon(Icons.home_work), text: 'EMI'),
            Tab(icon: Icon(Icons.credit_card), text: 'Payoff'),
            Tab(icon: Icon(Icons.percent), text: 'Interest'),
            Tab(icon: Icon(Icons.volunteer_activism), text: 'Tip'),
            Tab(icon: Icon(Icons.currency_exchange), text: 'Currency'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          RegularCalculator(),
          EmiCalculator(),
          LoanPayoffCalculator(),
          InterestCalculator(),
          TipCalculator(),
          CurrencyConverter(),
        ],
      ),
    );
  }
}

// ============== REGULAR CALCULATOR ==============
class RegularCalculator extends StatefulWidget {
  const RegularCalculator({super.key});

  @override
  State<RegularCalculator> createState() => _RegularCalculatorState();
}

class _RegularCalculatorState extends State<RegularCalculator> {
  String _display = '0';
  String _currentInput = '0';
  String _operation = '';
  double _firstOperand = 0;
  List<String> _history = [];

  void _onDigitPressed(String digit) {
    setState(() {
      if (_currentInput == '0' && digit != '.') {
        _currentInput = digit;
      } else if (digit == '.' && _currentInput.contains('.')) {
        return;
      } else {
        _currentInput += digit;
      }
      _display = _currentInput;
    });
  }

  void _onOperationPressed(String operation) {
    setState(() {
      if (_firstOperand == 0 && _operation.isEmpty) {
        _firstOperand = double.tryParse(_currentInput) ?? 0;
      } else if (_operation.isNotEmpty) {
        _calculateResult();
      }
      _operation = operation;
      _currentInput = '0';
    });
  }

  void _calculateResult() {
    if (_operation.isEmpty) return;
    
    double secondOperand = double.tryParse(_currentInput) ?? 0;
    double result = 0;

    switch (_operation) {
      case '+':
        result = _firstOperand + secondOperand;
        break;
      case '-':
        result = _firstOperand - secondOperand;
        break;
      case '×':
        result = _firstOperand * secondOperand;
        break;
      case '÷':
        if (secondOperand != 0) {
          result = _firstOperand / secondOperand;
        } else {
          _display = 'Error';
          _currentInput = '0';
          _operation = '';
          _firstOperand = 0;
          return;
        }
        break;
      case '%':
        result = _firstOperand % secondOperand;
        break;
    }

    String historyEntry = '$_firstOperand $_operation $_currentInput = $result';
    _history.insert(0, historyEntry);
    if (_history.length > 10) _history.removeLast();

    _display = _formatNumber(result);
    _currentInput = _formatNumber(result);
    _firstOperand = result;
    _operation = '';
  }

  String _formatNumber(double num) {
    if (num == num.roundToDouble()) {
      return num.toInt().toString();
    }
    return num.toStringAsFixed(8).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }

  void _onEqualsPressed() {
    _calculateResult();
  }

  void _onClearPressed() {
    setState(() {
      _display = '0';
      _currentInput = '0';
      _operation = '';
      _firstOperand = 0;
    });
  }

  void _onBackspacePressed() {
    setState(() {
      if (_currentInput.length > 1) {
        _currentInput = _currentInput.substring(0, _currentInput.length - 1);
      } else {
        _currentInput = '0';
      }
      _display = _currentInput;
    });
  }

  void _toggleSign() {
    setState(() {
      if (_currentInput != '0') {
        if (_currentInput.startsWith('-')) {
          _currentInput = _currentInput.substring(1);
        } else {
          _currentInput = '-$_currentInput';
        }
        _display = _currentInput;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // History section
        Expanded(
          flex: 2,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            alignment: Alignment.bottomRight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (_history.isNotEmpty) ...[
                  Text(
                    _history.first,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withOpacity(0.5),
                        ),
                  ),
                  const SizedBox(height: 4),
                ],
                SingleChildScrollView(
                  reverse: true,
                  child: Text(
                    _display,
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Button grid
        Expanded(
          flex: 4,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                _buildButtonRow([
                  _CalculatorButton('C', AppColors.error, _onClearPressed),
                  _CalculatorButton('⌫', AppColors.primary, _onBackspacePressed),
                  _CalculatorButton('%', AppColors.primary, () => _onOperationPressed('%')),
                  _CalculatorButton('÷', AppColors.primary, () => _onOperationPressed('÷')),
                ]),
                _buildButtonRow([
                  _CalculatorButton('7', null, () => _onDigitPressed('7')),
                  _CalculatorButton('8', null, () => _onDigitPressed('8')),
                  _CalculatorButton('9', null, () => _onDigitPressed('9')),
                  _CalculatorButton('×', AppColors.primary, () => _onOperationPressed('×')),
                ]),
                _buildButtonRow([
                  _CalculatorButton('4', null, () => _onDigitPressed('4')),
                  _CalculatorButton('5', null, () => _onDigitPressed('5')),
                  _CalculatorButton('6', null, () => _onDigitPressed('6')),
                  _CalculatorButton('-', AppColors.primary, () => _onOperationPressed('-')),
                ]),
                _buildButtonRow([
                  _CalculatorButton('1', null, () => _onDigitPressed('1')),
                  _CalculatorButton('2', null, () => _onDigitPressed('2')),
                  _CalculatorButton('3', null, () => _onDigitPressed('3')),
                  _CalculatorButton('+', AppColors.primary, () => _onOperationPressed('+')),
                ]),
                _buildButtonRow([
                  _CalculatorButton('±', null, _toggleSign),
                  _CalculatorButton('0', null, () => _onDigitPressed('0')),
                  _CalculatorButton('.', null, () => _onDigitPressed('.')),
                  _CalculatorButton('=', AppColors.secondary, _onEqualsPressed),
                ]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildButtonRow(List<_CalculatorButton> buttons) {
    return Expanded(
      child: Row(
        children: buttons.map((btn) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: ElevatedButton(
                onPressed: btn.onPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: btn.backgroundColor ??
                      Theme.of(context).colorScheme.surface,
                  foregroundColor: btn.textColor ??
                      Theme.of(context).colorScheme.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: Text(
                  btn.text,
                  style: TextStyle(
                    fontSize: btn.text.length > 1 ? 18 : 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Color? get _textColor => null;
}

class _CalculatorButton {
  final String text;
  final Color? backgroundColor;
  final Color? textColor;
  final VoidCallback onPressed;

  _CalculatorButton(this.text, this.backgroundColor, this.onPressed)
      : textColor = null;
}

// ============== EMI CALCULATOR ==============
class EmiCalculator extends StatefulWidget {
  const EmiCalculator({super.key});

  @override
  State<EmiCalculator> createState() => _EmiCalculatorState();
}

class _EmiCalculatorState extends State<EmiCalculator> {
  final _principalController = TextEditingController();
  final _rateController = TextEditingController();
  final _tenureController = TextEditingController();

  double _monthlyEmi = 0;
  double _totalInterest = 0;
  double _totalAmount = 0;
  List<AmortizationEntry> _amortizationTable = [];

  @override
  void initState() {
    super.initState();
    _principalController.addListener(_calculateEmi);
    _rateController.addListener(_calculateEmi);
    _tenureController.addListener(_calculateEmi);
  }

  @override
  void dispose() {
    _principalController.dispose();
    _rateController.dispose();
    _tenureController.dispose();
    super.dispose();
  }

  void _calculateEmi() {
    double principal = double.tryParse(_principalController.text) ?? 0;
    double annualRate = double.tryParse(_rateController.text) ?? 0;
    int tenureMonths = int.tryParse(_tenureController.text) ?? 0;

    if (principal <= 0 || annualRate <= 0 || tenureMonths <= 0) {
      setState(() {
        _monthlyEmi = 0;
        _totalInterest = 0;
        _totalAmount = 0;
        _amortizationTable = [];
      });
      return;
    }

    double monthlyRate = annualRate / 12 / 100;
    double emi = principal * monthlyRate * 
        (pow(1 + monthlyRate, tenureMonths) / 
        (pow(1 + monthlyRate, tenureMonths) - 1));

    double totalAmount = emi * tenureMonths;
    double totalInterest = totalAmount - principal;

    // Generate amortization table
    List<AmortizationEntry> table = [];
    double balance = principal;
    
    for (int month = 1; month <= tenureMonths; month++) {
      double interestPayment = balance * monthlyRate;
      double principalPayment = emi - interestPayment;
      balance -= principalPayment;
      if (balance < 0) balance = 0;
      
      table.add(AmortizationEntry(
        month: month,
        principal: principalPayment,
        interest: interestPayment,
        balance: balance,
      ));
    }

    setState(() {
      _monthlyEmi = emi;
      _totalInterest = totalInterest;
      _totalAmount = totalAmount;
      _amortizationTable = table;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Input fields
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Loan Details',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _principalController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Principal Amount (₹)',
                      prefixIcon: Icon(Icons.account_balance),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Annual Interest Rate (%)',
                      prefixIcon: Icon(Icons.percent),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _tenureController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Tenure (months)',
                      prefixIcon: Icon(Icons.calendar_month),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Results
          if (_monthlyEmi > 0) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EMI Results',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    _ResultRow(
                      label: 'Monthly EMI',
                      value: _currencyFormat.format(_monthlyEmi),
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: 'Total Interest',
                      value: _currencyFormat.format(_totalInterest),
                      color: AppColors.error,
                    ),
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: 'Total Amount',
                      value: _currencyFormat.format(_totalAmount),
                      color: AppColors.secondary,
                    ),
                    const SizedBox(height: 16),
                    // Pie Chart
                    SizedBox(
                      height: 180,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 40,
                          sections: [
                            PieChartSectionData(
                              value: _totalAmount - _totalInterest,
                              title: 'Principal',
                              color: AppColors.primary,
                              radius: 50,
                              titleStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            PieChartSectionData(
                              value: _totalInterest,
                              title: 'Interest',
                              color: AppColors.error,
                              radius: 50,
                              titleStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Amortization Table
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Amortization Schedule',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 300,
                      child: ListView.builder(
                        itemCount: _amortizationTable.length,
                        itemBuilder: (context, index) {
                          final entry = _amortizationTable[index];
                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withOpacity(0.1),
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 40,
                                  child: Text(
                                    '${entry.month}',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _currencyFormat.format(entry.principal),
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: AppColors.primary,
                                        ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _currencyFormat.format(entry.interest),
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: AppColors.error,
                                        ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _currencyFormat.format(entry.balance),
                                    style: Theme.of(context).textTheme.bodySmall,
                                    textAlign: TextAlign.right,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ResultRow({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
        ),
      ],
    );
  }
}

class AmortizationEntry {
  final int month;
  final double principal;
  final double interest;
  final double balance;

  AmortizationEntry({
    required this.month,
    required this.principal,
    required this.interest,
    required this.balance,
  });
}

double pow(double base, int exponent) {
  double result = 1;
  for (int i = 0; i < exponent; i++) {
    result *= base;
  }
  return result;
}

// ============== LOAN PAYOFF CALCULATOR ==============
class LoanPayoffCalculator extends StatefulWidget {
  const LoanPayoffCalculator({super.key});

  @override
  State<LoanPayoffCalculator> createState() => _LoanPayoffCalculatorState();
}

class _LoanPayoffCalculatorState extends State<LoanPayoffCalculator> {
  final _balanceController = TextEditingController();
  final _rateController = TextEditingController();
  final _emiController = TextEditingController();
  double _extraPayment = 0;

  int _monthsRemaining = 0;
  double _totalInterestRemaining = 0;
  int _newMonthsRemaining = 0;
  double _interestSaved = 0;
  int _monthsSaved = 0;

  @override
  void initState() {
    super.initState();
    _balanceController.addListener(_calculatePayoff);
    _rateController.addListener(_calculatePayoff);
    _emiController.addListener(_calculatePayoff);
  }

  @override
  void dispose() {
    _balanceController.dispose();
    _rateController.dispose();
    _emiController.dispose();
    super.dispose();
  }

  void _calculatePayoff() {
    double balance = double.tryParse(_balanceController.text) ?? 0;
    double annualRate = double.tryParse(_rateController.text) ?? 0;
    double emi = double.tryParse(_emiController.text) ?? 0;

    if (balance <= 0 || annualRate <= 0 || emi <= 0) {
      setState(() {
        _monthsRemaining = 0;
        _totalInterestRemaining = 0;
        _newMonthsRemaining = 0;
        _interestSaved = 0;
        _monthsSaved = 0;
      });
      return;
    }

    double monthlyRate = annualRate / 12 / 100;

    // Calculate months remaining without extra payment
    int months = 0;
    double totalInterest = 0;
    double tempBalance = balance;
    
    while (tempBalance > 0 && months < 600) {
      double interestPayment = tempBalance * monthlyRate;
      double principalPayment = emi - interestPayment;
      totalInterest += interestPayment;
      tempBalance -= principalPayment;
      months++;
    }

    // Calculate with extra payment
    int newMonths = 0;
    double newTotalInterest = 0;
    double tempBalance2 = balance;
    
    while (tempBalance2 > 0 && newMonths < 600) {
      double interestPayment = tempBalance2 * monthlyRate;
      double principalPayment = (emi + _extraPayment) - interestPayment;
      newTotalInterest += interestPayment;
      tempBalance2 -= principalPayment;
      newMonths++;
    }

    setState(() {
      _monthsRemaining = months;
      _totalInterestRemaining = totalInterest;
      _newMonthsRemaining = newMonths;
      _interestSaved = totalInterest - newTotalInterest;
      _monthsSaved = months - newMonths;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Input fields
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Loan Details',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _balanceController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Outstanding Balance (₹)',
                      prefixIcon: Icon(Icons.account_balance_wallet),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Interest Rate (% p.a.)',
                      prefixIcon: Icon(Icons.percent),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emiController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Current EMI (₹)',
                      prefixIcon: Icon(Icons.currency_rupee),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Extra payment slider
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Extra Monthly Payment',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'If I pay ₹${_extraPayment.toInt()} extra per month',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.primary,
                        ),
                  ),
                  Slider(
                    value: _extraPayment,
                    min: 0,
                    max: 10000,
                    divisions: 100,
                    label: '₹${_extraPayment.toInt()}',
                    onChanged: (value) {
                      setState(() {
                        _extraPayment = value;
                      });
                      _calculatePayoff();
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('₹0'),
                      Text(
                        '₹${_extraPayment.toInt()}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Text('₹10,000'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Results
          if (_monthsRemaining > 0) ...[
            Card(
              color: AppColors.primary.withOpacity(0.1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current Status',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Months remaining'),
                        Text(
                          '$_monthsRemaining months',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total interest remaining'),
                        Text(
                          _currencyFormat.format(_totalInterestRemaining),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (_extraPayment > 0) ...[
              Card(
                color: AppColors.secondary.withOpacity(0.1),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.celebration, color: AppColors.secondary),
                          const SizedBox(width: 8),
                          Text(
                            'With Extra Payment',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: AppColors.secondary,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('New payoff time'),
                          Text(
                            '$_newMonthsRemaining months',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Interest saved'),
                          Text(
                            _currencyFormat.format(_interestSaved),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Time saved'),
                          Text(
                            '$_monthsSaved months early',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ============== INTEREST CALCULATOR ==============
class InterestCalculator extends StatefulWidget {
  const InterestCalculator({super.key});

  @override
  State<InterestCalculator> createState() => _InterestCalculatorState();
}

class _InterestCalculatorState extends State<InterestCalculator> {
  bool _isCompoundInterest = true;
  final _principalController = TextEditingController();
  final _rateController = TextEditingController();
  final _timeController = TextEditingController();
  int _compoundingFrequency = 12; // Monthly

  double _interestEarned = 0;
  double _maturityAmount = 0;

  final Map<int, String> _frequencyLabels = {
    1: 'Annually',
    2: 'Semi-annually',
    4: 'Quarterly',
    12: 'Monthly',
    365: 'Daily',
  };

  @override
  void initState() {
    super.initState();
    _principalController.addListener(_calculateInterest);
    _rateController.addListener(_calculateInterest);
    _timeController.addListener(_calculateInterest);
  }

  @override
  void dispose() {
    _principalController.dispose();
    _rateController.dispose();
    _timeController.dispose();
    super.dispose();
  }

  void _calculateInterest() {
    double principal = double.tryParse(_principalController.text) ?? 0;
    double rate = double.tryParse(_rateController.text) ?? 0;
    double timeYears = double.tryParse(_timeController.text) ?? 0;

    if (principal <= 0 || rate <= 0 || timeYears <= 0) {
      setState(() {
        _interestEarned = 0;
        _maturityAmount = 0;
      });
      return;
    }

    double n = _compoundingFrequency.toDouble();
    double r = rate / 100;

    if (_isCompoundInterest) {
      // Compound Interest: A = P(1 + r/n)^(nt)
      double maturity = principal * pow(1 + r / n, n * timeYears);
      _maturityAmount = maturity;
      _interestEarned = maturity - principal;
    } else {
      // Simple Interest: A = P(1 + rt)
      double maturity = principal * (1 + r * timeYears);
      _maturityAmount = maturity;
      _interestEarned = maturity - principal;
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Interest type toggle
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('Simple Interest'),
                      selected: !_isCompoundInterest,
                      onSelected: (selected) {
                        setState(() {
                          _isCompoundInterest = false;
                        });
                        _calculateInterest();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('Compound Interest'),
                      selected: _isCompoundInterest,
                      onSelected: (selected) {
                        setState(() {
                          _isCompoundInterest = true;
                        });
                        _calculateInterest();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Input fields
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Investment Details',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _principalController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Principal Amount (₹)',
                      prefixIcon: Icon(Icons.account_balance_wallet),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Annual Interest Rate (%)',
                      prefixIcon: Icon(Icons.percent),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _timeController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Time Period (years)',
                      prefixIcon: Icon(Icons.access_time),
                    ),
                  ),
                  if (_isCompoundInterest) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      value: _compoundingFrequency,
                      decoration: const InputDecoration(
                        labelText: 'Compounding Frequency',
                        prefixIcon: Icon(Icons.repeat),
                      ),
                      items: _frequencyLabels.entries.map((entry) {
                        return DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _compoundingFrequency = value!;
                        });
                        _calculateInterest();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Results
          if (_maturityAmount > 0) ...[
            Card(
              color: AppColors.secondary.withOpacity(0.1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Results',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    _ResultRow(
                      label: 'Principal',
                      value: _currencyFormat.format(
                        double.tryParse(_principalController.text) ?? 0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: _isCompoundInterest ? 'Compound Interest' : 'Simple Interest',
                      value: _currencyFormat.format(_interestEarned),
                      color: AppColors.secondary,
                    ),
                    const Divider(height: 24),
                    _ResultRow(
                      label: 'Maturity Amount',
                      value: _currencyFormat.format(_maturityAmount),
                      color: AppColors.primary,
                      isBold: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============== TIP CALCULATOR ==============
class TipCalculator extends StatefulWidget {
  const TipCalculator({super.key});

  @override
  State<TipCalculator> createState() => _TipCalculatorState();
}

class _TipCalculatorState extends State<TipCalculator> {
  final _billController = TextEditingController();
  double _tipPercentage = 15;
  int _numberOfPeople = 1;

  double _tipAmount = 0;
  double _totalBill = 0;
  double _tipPerPerson = 0;
  double _totalPerPerson = 0;

  @override
  void initState() {
    super.initState();
    _billController.addListener(_calculateTip);
  }

  @override
  void dispose() {
    _billController.dispose();
    super.dispose();
  }

  void _calculateTip() {
    double bill = double.tryParse(_billController.text) ?? 0;

    if (bill <= 0) {
      setState(() {
        _tipAmount = 0;
        _totalBill = 0;
        _tipPerPerson = 0;
        _totalPerPerson = 0;
      });
      return;
    }

    double tip = bill * (_tipPercentage / 100);
    double total = bill + tip;

    setState(() {
      _tipAmount = tip;
      _totalBill = total;
      _tipPerPerson = tip / _numberOfPeople;
      _totalPerPerson = total / _numberOfPeople;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bill amount
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bill Details',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _billController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Bill Amount (₹)',
                      prefixIcon: Icon(Icons.receipt_long),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Tip percentage slider
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tip Percentage',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_tipPercentage.toInt()}%',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  Slider(
                    value: _tipPercentage,
                    min: 0,
                    max: 30,
                    divisions: 30,
                    label: '${_tipPercentage.toInt()}%',
                    onChanged: (value) {
                      setState(() {
                        _tipPercentage = value;
                      });
                      _calculateTip();
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('0%'),
                      const Text('15%'),
                      const Text('30%'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Quick tip buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [10, 15, 18, 20, 25].map((percent) {
                      return OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _tipPercentage = percent.toDouble();
                          });
                          _calculateTip();
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _tipPercentage == percent.toDouble()
                              ? AppColors.primary.withOpacity(0.1)
                              : null,
                        ),
                        child: Text('$percent%'),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Number of people
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Split the Bill',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      IconButton(
                        onPressed: _numberOfPeople > 1
                            ? () {
                                setState(() {
                                  _numberOfPeople--;
                                });
                                _calculateTip();
                              }
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                        color: AppColors.primary,
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            '$_numberOfPeople ${_numberOfPeople == 1 ? 'person' : 'people'}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _numberOfPeople++;
                          });
                          _calculateTip();
                        },
                        icon: const Icon(Icons.add_circle_outline),
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Results
          if (_totalBill > 0) ...[
            Card(
              color: AppColors.secondary.withOpacity(0.1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Breakdown',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    _ResultRow(
                      label: 'Bill Amount',
                      value: _currencyFormat.format(
                        double.tryParse(_billController.text) ?? 0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: 'Tip (${_tipPercentage.toInt()}%)',
                      value: _currencyFormat.format(_tipAmount),
                      color: AppColors.secondary,
                    ),
                    const Divider(height: 24),
                    _ResultRow(
                      label: 'Total Bill',
                      value: _currencyFormat.format(_totalBill),
                      color: AppColors.primary,
                      isBold: true,
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),
                    if (_numberOfPeople > 1) ...[
                      _ResultRow(
                        label: 'Tip per person',
                        value: _currencyFormat.format(_tipPerPerson),
                        color: AppColors.secondary,
                      ),
                      const SizedBox(height: 8),
                      _ResultRow(
                        label: 'Total per person',
                        value: _currencyFormat.format(_totalPerPerson),
                        color: AppColors.primary,
                        isBold: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============== CURRENCY CONVERTER ==============
class CurrencyConverter extends StatefulWidget {
  const CurrencyConverter({super.key});

  @override
  State<CurrencyConverter> createState() => _CurrencyConverterState();
}

class _CurrencyConverterState extends State<CurrencyConverter> {
  final _amountController = TextEditingController(text: '1');
  
  String _fromCurrency = 'USD';
  String _toCurrency = 'INR';
  double _convertedAmount = 0;
  DateTime _lastUpdated = DateTime.now();

  // Exchange rates (base: USD) - can be stored locally
  static final Map<String, double> _defaultRates = {
    'USD': 1.0,
    'INR': 83.12,
    'EUR': 0.92,
    'GBP': 0.79,
    'AED': 3.67,
    'JPY': 149.50,
    'CAD': 1.36,
    'AUD': 1.53,
    'SGD': 1.34,
    'CHF': 0.88,
  };

  Map<String, double> _exchangeRates = {};

  final List<String> _popularPairs = ['USD', 'INR', 'EUR', 'GBP', 'AED'];

  @override
  void initState() {
    super.initState();
    _loadRates();
    _amountController.addListener(_convert);
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _loadRates() {
    setState(() {
      _exchangeRates = Map.from(_defaultRates);
    });
    _convert();
  }

  void _convert() {
    double amount = double.tryParse(_amountController.text) ?? 0;
    
    // Convert through USD as base
    double amountInUSD = amount / (_exchangeRates[_fromCurrency] ?? 1);
    double converted = amountInUSD * (_exchangeRates[_toCurrency] ?? 1);

    setState(() {
      _convertedAmount = converted;
    });
  }

  void _swapCurrencies() {
    setState(() {
      String temp = _fromCurrency;
      _fromCurrency = _toCurrency;
      _toCurrency = temp;
    });
    _convert();
  }

  void _setPopularPair(String currency) {
    setState(() {
      _fromCurrency = currency;
      _toCurrency = 'INR';
    });
    _convert();
  }

  void _showUpdateRatesDialog() {
    final Map<String, TextEditingController> controllers = {};
    
    for (var entry in _exchangeRates.entries) {
      controllers[entry.key] = TextEditingController(text: entry.value.toString());
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Exchange Rates'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _exchangeRates.length,
            itemBuilder: (context, index) {
              String currency = _exchangeRates.keys.elementAt(index);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: TextField(
                  controller: controllers[currency],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: '1 USD = ? $currency',
                    isDense: true,
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                for (var entry in controllers.entries) {
                  double rate = double.tryParse(entry.value.text) ?? _defaultRates[entry.key]!;
                  _exchangeRates[entry.key] = rate;
                }
                _lastUpdated = DateTime.now();
              });
              _convert();
              Navigator.pop(context);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Popular pairs
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Popular Pairs',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _popularPairs.map((currency) {
                      return ActionChip(
                        avatar: const Icon(Icons.arrow_forward, size: 16),
                        label: Text('INR → $currency'),
                        onPressed: () => _setPopularPair(currency),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Converter
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // From currency
                  TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    style: Theme.of(context).textTheme.headlineSmall,
                    decoration: InputDecoration(
                      labelText: 'Amount',
                      prefixIcon: const Icon(Icons.attach_money),
                      suffixDropdown: DropdownButton<String>(
                        value: _fromCurrency,
                        underline: const SizedBox(),
                        items: _exchangeRates.keys.map((currency) {
                          return DropdownMenuItem(
                            value: currency,
                            child: Text(currency),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _fromCurrency = value!;
                          });
                          _convert();
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Swap button
                  IconButton(
                    onPressed: _swapCurrencies,
                    icon: const Icon(Icons.swap_vert),
                    iconSize: 32,
                    color: AppColors.primary,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary.withOpacity(0.1),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // To currency
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.currency_rupee, color: AppColors.secondary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _convertedAmount.toStringAsFixed(2),
                                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.secondary,
                                    ),
                              ),
                              Text(
                                _toCurrency,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        DropdownButton<String>(
                          value: _toCurrency,
                          underline: const SizedBox(),
                          items: _exchangeRates.keys.map((currency) {
                            return DropdownMenuItem(
                              value: currency,
                              child: Text(currency),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _toCurrency = value!;
                            });
                            _convert();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Last updated
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.update, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Rates last updated: ${DateFormat.yMMMd().add_jm().format(_lastUpdated)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _showUpdateRatesDialog,
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Update'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Quick reference
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quick Reference (1 $_fromCurrency)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  ..._exchangeRates.entries.where((e) => e.key != _fromCurrency).map((entry) {
                    double rate = (_exchangeRates[_fromCurrency] ?? 1) / entry.value;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(entry.key),
                          Text(
                            '${entry.key == 'INR' ? '₹' : ''}${rate.toStringAsFixed(4)}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
