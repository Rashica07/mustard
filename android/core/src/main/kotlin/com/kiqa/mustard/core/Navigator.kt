package com.kiqa.mustard.core

import com.kiqa.mustard.core.generated.Route

/** Where the user is and how they got there. The same rules run on the Mac. */
data class Navigator(val stack: List<Route> = listOf(Route.home)) {
    val current get() = stack.lastOrNull() ?: Route.home
    val canGoBack get() = stack.size > 1

    /** The tab that should look selected: the nearest one below the current screen. */
    val tab get() = stack.lastOrNull { it in Route.tabs }

    fun open(route: Route): Navigator = when {
        route == current -> this
        route in Route.tabs -> Navigator(if (route == Route.home) listOf(Route.home) else listOf(Route.home, route))
        route in stack -> Navigator(stack.take(stack.indexOf(route) + 1))
        else -> Navigator(stack + route)
    }

    /** null when there is nowhere left to go and the app may close. */
    fun back(): Navigator? = if (canGoBack) Navigator(stack.dropLast(1)) else null
}
