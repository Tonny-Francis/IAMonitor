import SwiftUI

struct TaskBudgetView: View {
    @EnvironmentObject var budgetManager: BudgetManager
    @State private var showingAddTask = false
    @State private var newTaskName = ""
    @State private var newTaskMinutes = 60

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                addTaskButton
                taskList
            }
            .padding(12)
        }
        .sheet(isPresented: $showingAddTask) {
            addTaskSheet
        }
    }

    private var addTaskButton: some View {
        Button(action: { showingAddTask = true }) {
            HStack {
                Image(systemName: "plus.circle.fill")
                Text("Nova tarefa")
                    .font(.callout)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(.bordered)
    }

    private var taskList: some View {
        ForEach(budgetManager.tasks) { task in
            TaskRow(task: task)
        }
    }

    private var addTaskSheet: some View {
        VStack(spacing: 16) {
            Text("Nova Tarefa")
                .font(.headline)

            TextField("Nome da tarefa", text: $newTaskName)
                .textFieldStyle(.roundedBorder)

            Stepper("Budget: \(newTaskMinutes) min", value: $newTaskMinutes, in: 15...480, step: 15)

            HStack {
                Button("Cancelar") {
                    showingAddTask = false
                    newTaskName = ""
                    newTaskMinutes = 60
                }
                .buttonStyle(.bordered)

                Button("Adicionar") {
                    let task = TaskBudget(
                        name: newTaskName,
                        allocatedMinutes: newTaskMinutes
                    )
                    budgetManager.addTask(task)
                    showingAddTask = false
                    newTaskName = ""
                    newTaskMinutes = 60
                }
                .buttonStyle(.borderedProminent)
                .disabled(newTaskName.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 300)
    }
}

struct TaskRow: View {
    @EnvironmentObject var budgetManager: BudgetManager
    let task: TaskBudget

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Button(action: { budgetManager.toggleTask(task.id) }) {
                    Image(systemName: task.isActive ? "play.circle.fill" : "play.circle")
                        .foregroundStyle(task.isActive ? .green : .secondary)
                }
                .buttonStyle(.plain)

                Text(task.name)
                    .font(.callout)
                    .fontWeight(task.isActive ? .semibold : .regular)

                Spacer()

                Text("\(task.remainingMinutes)m")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(task.isOverBudget ? .red : .secondary)
            }

            ProgressView(value: task.progress)
                .tint(progressColor(for: task))

            HStack {
                Text("\(task.usedMinutes)/\(task.allocatedMinutes) min")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                if task.isOverBudget {
                    Text("OVER BUDGET")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(10)
        .background(task.isActive ? Color.green.opacity(0.05) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(task.isActive ? Color.green.opacity(0.3) : Color.gray.opacity(0.2), lineWidth: 1)
        )
    }

    private func progressColor(for task: TaskBudget) -> Color {
        if task.progress < 0.5 { return .green }
        if task.progress < 0.8 { return .yellow }
        return .red
    }
}
